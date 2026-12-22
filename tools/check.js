#!/usr/bin/env node
// Checks Pocket Goblin's Lua files before installing or releasing.
//
//   node tools/check.js
//
// Needs luaparse and fengari: npm install luaparse@0.3.1 fengari@0.1.4
//
// Errors (exit code 1):
//   - a file the TOC lists is missing, or a .lua file isn't in the TOC
//   - syntax errors (Lua 5.1, as in the game)
//   - files the game wouldn't load: compiled with fengari, which has the
//     same limits as the game, like 200 locals in a chunk ("main function
//     has more than 200 local variables")
//   - a global written that isn't ours (PocketGoblin..., BINDING_NAME_...,
//     SLASH_...): usually a missing "local"
//   - a global read whose name is a local elsewhere in the same file: code
//     outside the do ... end block, or before the line, that declares it
//   - a lowercase global read that isn't a known Lua or WoW function: a typo
// Warnings:
//   - a file's main chunk close to the 200-local limit
//   - locals that are never used

const fs = require('fs');
const path = require('path');
const lp = require('luaparse');
const { lua, lauxlib, to_luastring, to_jsstring } = require('fengari');

const ROOT = path.join(__dirname, '..');
const TOC = 'PocketGoblin.toc';
const LOCAL_LIMIT = 200;
const LOCAL_WARNING = 180;

// Globals we may set: the saved variable, key bindings, slash commands.
const OWN_GLOBAL = /^(PocketGoblin|BINDING_NAME_|SLASH_)/;

// Lowercase globals that exist: Lua's and WoW's. Add one here when the
// addon starts using it.
const KNOWN_LOWERCASE = new Set([
  'assert', 'bit', 'coroutine', 'date', 'debugstack', 'error', 'format', 'geterrorhandler', 'getmetatable',
  'hooksecurefunc', 'ipairs', 'issecretvalue', 'math', 'max', 'min', 'next', 'pairs', 'pcall', 'print',
  'rawequal', 'rawget', 'rawset', 'securecall', 'select', 'setmetatable', 'string', 'strjoin', 'strsplit',
  'strtrim', 'table', 'tContains', 'time', 'tinsert', 'tonumber', 'tostring', 'tremove', 'type', 'unpack',
  'wipe', 'xpcall',
]);

const errors = [];
const warnings = [];
const error = (file, line, text) => errors.push(`${file}${line ? ':' + line : ''}: ${text}`);
const warn = (file, line, text) => warnings.push(`${file}${line ? ':' + line : ''}: ${text}`);

// Files are UTF-8; reading them as latin1 keeps every byte as-is.
const read = (file) => fs.readFileSync(path.join(ROOT, file), 'latin1');

// The Lua files the TOC loads, in order.
function TocFiles() {
  const files = [];
  for (const raw of read(TOC).split(/\r?\n/)) {
    const line = raw.trim();
    if (line && !line.startsWith('#')) files.push(line.replace(/\\/g, '/'));
  }
  for (const file of files) {
    if (!fs.existsSync(path.join(ROOT, file))) error(TOC, null, `lists ${file}, which doesn't exist`);
  }
  const listed = new Set(files);
  const walk = (dir) => {
    for (const entry of fs.readdirSync(path.join(ROOT, dir), { withFileTypes: true })) {
      const rel = dir ? `${dir}/${entry.name}` : entry.name;
      if (entry.isDirectory()) {
        if (!['.git', 'node_modules', 'tools', 'Art', '.release'].includes(entry.name)) walk(rel);
      } else if (rel.endsWith('.lua') && rel !== 'Locales/template.lua' && !listed.has(rel)) {
        error(TOC, null, `doesn't list ${rel}, so the game never loads it`);
      }
    }
  };
  walk('');
  return files.filter((file) => file.endsWith('.lua') && fs.existsSync(path.join(ROOT, file)));
}

// Compiles a file the way the game would (without running it).
function Compile(file, source) {
  const L = lauxlib.luaL_newstate();
  if (lauxlib.luaL_loadstring(L, to_luastring(source)) !== lua.LUA_OK) {
    const message = to_jsstring(lua.lua_tostring(L, -1)).replace(/^\[string "[^"]*"\]:/, 'line ');
    error(file, null, `doesn't compile: ${message}`);
  }
}

// Walks a file's syntax tree with its scopes: counts the main chunk's
// locals and reports globals and unused locals.
function Lint(file, ast) {
  const scopes = [];
  const localNames = new Set(); // every name declared local anywhere in the file
  const globalReads = []; // { name, line, declaring }
  let declaring = null; // the names a local statement is declaring while its values are read

  const push = () => scopes.push(new Map());
  const pop = () => {
    for (const [name, v] of scopes.pop()) {
      if (!v.used && !v.ignore && !name.startsWith('_')) warn(file, v.line, `local ${name} is never used`);
    }
  };
  const declare = (id, ignore) => {
    scopes[scopes.length - 1].set(id.name, { line: id.loc.start.line, used: false, ignore });
    localNames.add(id.name);
  };
  const lookup = (name) => {
    for (let i = scopes.length - 1; i >= 0; i--) if (scopes[i].has(name)) return scopes[i].get(name);
    return null;
  };
  const params = (fn, method) => {
    push();
    if (method) scopes[scopes.length - 1].set('self', { line: 0, used: true });
    for (const p of fn.parameters) if (p.type === 'Identifier') declare(p, true);
    block(fn.body);
    pop();
  };

  function expr(n, write) {
    if (!n) return;
    switch (n.type) {
      case 'Identifier': {
        const v = lookup(n.name);
        if (v) {
          if (!write) v.used = true;
        } else if (write) {
          if (!OWN_GLOBAL.test(n.name)) error(file, n.loc.start.line, `sets global ${n.name} (missing "local"?)`);
        } else {
          globalReads.push({ name: n.name, line: n.loc.start.line, declaring: declaring && declaring.has(n.name) });
        }
        return;
      }
      case 'FunctionDeclaration': params(n, false); return;
      case 'MemberExpression': expr(n.base); return;
      case 'IndexExpression': expr(n.base); expr(n.index); return;
      case 'CallExpression': expr(n.base); n.arguments.forEach((a) => expr(a)); return;
      case 'TableCallExpression': expr(n.base); expr(n.arguments); return;
      case 'StringCallExpression': expr(n.base); return;
      case 'TableConstructorExpression':
        for (const field of n.fields) {
          if (field.type === 'TableKey') expr(field.key);
          expr(field.value);
        }
        return;
      case 'BinaryExpression': case 'LogicalExpression': expr(n.left); expr(n.right); return;
      case 'UnaryExpression': expr(n.argument); return;
      default: return;
    }
  }

  function block(body) { body.forEach(stmt); }

  function stmt(s) {
    switch (s.type) {
      case 'LocalStatement': {
        const outer = declaring;
        declaring = new Set(s.variables.map((v) => v.name));
        s.init.forEach((e) => expr(e));
        declaring = outer;
        // local ADDON_NAME, ns = ... : the names are the convention, used or not.
        const vararg = s.init.length === 1 && s.init[0].type === 'VarargLiteral';
        s.variables.forEach((v) => declare(v, vararg));
        return;
      }
      case 'AssignmentStatement':
        s.init.forEach((e) => expr(e));
        s.variables.forEach((v) => expr(v, v.type === 'Identifier'));
        return;
      case 'CallStatement': expr(s.expression); return;
      case 'FunctionDeclaration':
        if (s.isLocal) {
          declare(s.identifier);
          params(s, false);
        } else {
          if (s.identifier.type === 'Identifier') expr(s.identifier, true);
          else expr(s.identifier);
          params(s, s.identifier.type === 'MemberExpression' && s.identifier.indexer === ':');
        }
        return;
      case 'IfStatement':
        for (const clause of s.clauses) {
          if (clause.condition) expr(clause.condition);
          push(); block(clause.body); pop();
        }
        return;
      case 'WhileStatement': expr(s.condition); push(); block(s.body); pop(); return;
      case 'RepeatStatement': push(); block(s.body); expr(s.condition); pop(); return;
      case 'DoStatement': push(); block(s.body); pop(); return;
      case 'ForNumericStatement':
        expr(s.start); expr(s.end); expr(s.step);
        push(); declare(s.variable, true); block(s.body); pop();
        return;
      case 'ForGenericStatement':
        s.iterators.forEach((e) => expr(e));
        push(); s.variables.forEach((v) => declare(v, true)); block(s.body); pop();
        return;
      case 'ReturnStatement': s.arguments.forEach((e) => expr(e)); return;
      default: return;
    }
  }

  push();
  block(ast.body);
  pop();

  for (const read of globalReads) {
    // local GetItemFamily = C_Item.GetItemFamily or GetItemFamily reads the global on purpose.
    if (localNames.has(read.name) && !read.declaring) {
      error(file, read.line, `${read.name} is a local elsewhere in this file but global here `
        + '(outside its do ... end block, or before its line?)');
    } else if (/^[a-z]/.test(read.name) && !KNOWN_LOWERCASE.has(read.name)) {
      error(file, read.line, `reads unknown global ${read.name} (a typo? if it's real, add it to KNOWN_LOWERCASE `
        + 'in tools/check.js)');
    }
  }
}

// The main chunk's locals, counted like Lua does: every name a top-level
// local statement declares, redeclared names included.
function MainLocals(ast) {
  let count = 0;
  for (const s of ast.body) {
    if (s.type === 'LocalStatement') count += s.variables.length;
    else if (s.type === 'FunctionDeclaration' && s.isLocal) count += 1;
  }
  return count;
}

const files = TocFiles();
const counts = [];
for (const file of files) {
  const source = read(file);
  let ast;
  try {
    ast = lp.parse(source, { luaVersion: '5.1', locations: true, encodingMode: 'pseudo-latin1' });
  } catch (e) {
    error(file, e.line, `syntax error: ${e.message}`);
    continue;
  }
  Compile(file, source);
  Lint(file, ast);
  const locals = MainLocals(ast);
  counts.push([file, locals]);
  if (locals > LOCAL_LIMIT) error(file, null, `${locals} locals in the main chunk; Lua allows ${LOCAL_LIMIT}`);
  else if (locals >= LOCAL_WARNING) warn(file, null, `${locals} locals in the main chunk, close to Lua's limit of ${LOCAL_LIMIT}`);
}

const busiest = counts.sort((a, b) => b[1] - a[1]).slice(0, 3).map(([f, n]) => `${f} ${n}`).join(', ');
console.log(`Checked ${files.length} files. Most main-chunk locals (limit ${LOCAL_LIMIT}): ${busiest}.`);
for (const w of warnings) console.log(`warning: ${w}`);
for (const e of errors) console.log(`error: ${e}`);
console.log(errors.length ? `${errors.length} error(s).` : 'No errors.');
process.exit(errors.length ? 1 : 0);
