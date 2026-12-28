# Pocket Goblin

A goblin lives in your bags. Every time you open a vendor it sells your junk,
repairs your gear and tells you what it earned. Made for **WoW Forever**.

## What it sells

You decide, with simple rules (all can be turned off):

- **Grey items**
- **White weapons and armor** once you're past the starting levels (from level 10 by default)
- **Food and drink you've outgrown** when you carry enough of something better, and every drink on warriors and rogues, which don't use mana
- **Cheap white items** below a price you choose (off by default; never class reagents or profession tools)
- **Soulbound gear you can't use**: gear your class can never wear, and mail or plate before you learn it at 40 (off by default)
- **Soulbound gear you've outgrown**, including mail or plate you'd outgrow before you learn to wear it at 40 (off by default)
- **Soulbound gear that isn't an upgrade** for you, by Pawn or item level, after you OK it at the vendor (off by default)
- **Soulbound armor lighter than you wear**, like leather on a warrior (off by default)
- **Soulbound recipes you already know, or for a profession you don't have**; ones you can trade are kept, and so are cooking, first aid and fishing recipes (off by default)
- **Anything on your auto-sell list**

Hover **Preview** on the Junk rules page to see exactly what would be sold right now, and why.

## Ask first

Nervous about an addon selling good gear? Choose a quality, **green**, **blue**
(the default) or **epic**, and anything a rule picks from that quality up
waits for your OK instead of being sold. The vendor panel lists it with its
value and the reason, and a **Sell** and **Keep** button. In your bags it gets
a coin with a question mark. Epics always ask.

## What it never sells

- Anything on your **keep list**
- Items whose name contains words you choose, item types you pick, or (without Auctionator or TradeSkillMaster) items worth more than a limit. Grey items still sell
- Weapons and armor that quests ask for
- **Profession tools**, like a Blacksmith Hammer, Skinning Knife, enchanting rod or Philosopher's Stone, and class tools like Thieves' Tools and shaman totems
- **Upgrades**: gear better than what you wear in its slot, or that would fill an empty one. With **Pawn** installed, Pawn decides
- **Gear you swap to**: green or better gear you've put on more than once in the last 30 days, like a resistance set or a swap weapon. Levelling gear you wore once and replaced still sells
- **Items to disenchant**: green and better weapons and armor worth more disenchanted than sold (by Auctionator's or TradeSkillMaster's prices for the materials). Characters without Enchanting keep the ones that aren't soulbound, to mail to your enchanter
- Items that earn at least 10 silver (or an amount you choose) more at the **auction house** than at a vendor, when Auctionator or TradeSkillMaster is installed. With both, choose whose price counts first; Auctionator prices older than a week don't count. The item's tooltip shows the price it's kept for and which addon it came from
- Items in an **equipment set**, which show the set's icon in your bags

None of these are destroyed by the trash can or Make room either.

## At the vendor

- **Sells your junk** as soon as you open a vendor, 12 at a time so every sale can be bought back
- **Vendor panel** next to the vendor window: *Sell junk*, the items waiting for your OK, and buyback of anything you sold, one item at a time or all at once. In the game's gamepad mode, LT and RT move between it and the vendor, and A presses its buttons
- **Auto-repair**, optionally from guild funds
- **Suggestions**: sell the same item yourself a few times and your goblin offers to auto-sell it; buy back something it sold twice and it offers to keep it
- **Warns** when another addon (OneForAll, Naowh Forever, RestedXP Guides, Leatrix Plus, Scrap and others) also sells junk at vendors, since two sellers can sell what you meant to keep

## In your bags

- **Alt+Right-click** any item to put it on the auto-sell list or the keep list
- **Coin and lock icons** on junk and kept items, a green **upgrade arrow** on better gear (with Pawn) and a violet **Disenchant icon** on gear worth more disenchanted than sold, in the default bags, Baganator, Bagnon, EllesmereUI's bags and Controller Forever's bags, plus **equipment set icons** in the default bags, Bagnon and EllesmereUI's. The settings show how each icon looks on one of your items
- **Trash can** for when no vendor is near: destroys your cheapest junk, with a confirmation and a value limit for the whole stack. Also on a hotkey
- **Make room** when your loot doesn't fit: a button on the loot window destroys your cheapest junk and loots, in one click
- **Open containers**: a button (and a hotkey) opens clams, sacks of loot and other containers, one per click
- The trash can and the open button sit on the default bags, Baganator, Bagnon and EllesmereUI's bags
- **Controller Forever's bags**: Y on an item changes whether it's sold, or destroys it if it's junk. Start's options have Open Containers and Destroy Cheapest Junk
- **Gamepad mode**: with the game's own gamepad mode, the sort, destroy and open buttons can be reached from the bags and pressed with A, and the destroy question takes A, B and Y
- **Sort button** on the default bags: stacks and sorts everything, with junk last
- **Bag space warning** when your bags are nearly full
- **Hotkeys** in the game's Key Bindings (Pocket Goblin): put the item under your mouse on the auto-sell or keep list, or destroy the cheapest junk. Pressing a key again leaves the item where it is, so a quick tap is always safe

## The goblin's ledger

- **History** of every vendor visit: what was sold (by the goblin or by you), buybacks and repairs, with a search for items and vendors and visits that fold away
- **What you sold**: every vendor sale added up by item type, quality or the junk rule that sold it, with the gold and share of each and your top items. Pick today, the last 7 or 14 days or all time, for one character or all of them
- **Gold per day**: a chart of your sales and repairs over the last 14 days. Hover a day for its net, click it to see what sold
- **Earnings** this session, today, per character and across all characters
- **Characters**: forget one you deleted, or merge one the game listed twice after renaming its realm
- **Repair costs and net profit** for the same periods: what you sold minus what you paid to repair. Hover for the full breakdown and your most expensive repair

## Your goblin, your way

- A goblin with **moods**, a **voice** and **milestones** for sales and repairs, who groans at big repair bills
- Or plain chat messages, only the summaries, or no chat at all
- **Profiles**, per character, each with its own auto-sell and keep lists. Import another profile's lists into yours without copying its settings
- **Share** your lists or a whole profile as text: paste it on another account, or give it to a friend
- **A short tour** for new players: the first time your bags open, bubbles point at the coin, the trash can and the open button, and at your first vendor, at the vendor panel. `/goblin tour` plays it again
- **What's new**: after an update with new features, a line in chat and a card at the top of the window say what's new, with a dot on the pages and settings that changed. **Show me** takes you straight to the setting (the chat line can be turned off)

## Commands

| Command | |
|---|---|
| `/goblin` | Open the window |
| `/goblin sell` | Sell junk now (vendor must be open) |
| `/goblin sort` | Stack and sort your bags |
| `/goblin add`, `keep`, `remove <item>` | Put an item on a list, or take it off |
| `/goblin chat [goblin\|plain\|summaries\|none]` | Choose how the goblin talks in chat |
| `/goblin profile [name]` | Show or switch this character's profile |
| `/goblin welcome` | Show the welcome window again |
| `/goblin tour` | A short tour of your bags and the vendor panel |
| `/goblin debug` | Details to copy into a bug report |

## Reporting bugs

Type `/goblin debug`, copy the text from the window that opens and include it in your report.

## Translations

Pocket Goblin is in English. Translations are welcome: see `Locales/` for how to add one.

## About me

Hi, I'm Graeslurk! I play WoW Forever and got tired of clicking through
vendor windows to sell junk, so I built a goblin to do it for me. Pocket
Goblin was my first addon, and I'm working on it in my spare time. I also
made Fanny Pack and Soul Warden.

Bug reports and ideas are very welcome: open an issue on GitHub (include
the text from `/goblin debug`).

If Pocket Goblin saves you some clicks and you'd like to say thanks, you can
[buy me a coffee](https://buymeacoffee.com/Graeslurk). It's completely
optional: the addon is and will stay free.

## License

All rights reserved, see `LICENSE`.
