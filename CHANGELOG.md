# Changelog

## 1.20.0

New:
- **Worth reselling**: your goblin spots what vendors sell for less than it goes for at the auction house. The vendor panel lists it with the profit and a **Buy** button, and what you buy to resell is kept from the junk sale for 30 days. Needs Auctionator or TradeSkillMaster, and works best with TradeSkillMaster and its desktop app, which also know how often things sell
- **Vendors nearby**: a small card with an arrow shows the nearest vendor that may have something to resell, and a list shows all of them in range. Click a vendor in the list to keep it on the card until you've been there. Right-click it to ignore it or one of its items, or to mark it on the map. A vendor you've visited comes back after 8 hours, or the time you choose. Neither opens in a fight, on a flight or in a dungeon
- **Your limits**: on the Vendor page, choose how near a vendor has to be, the least profit, how often something has to sell, and which kinds of goods to point out. White weapons and armor are left out at first. Everything there can be turned off
- `/goblin resale` opens or closes the list

## 1.19.0

New:
- **The vendor panel with a gamepad**: in the game's gamepad mode, the vendor panel is a window of its own, like the vendor and the bags. RT moves onto it and LT back, with the controller's icons under the window next in line. The D-pad moves between its buttons, A presses them and B goes back to the vendor. The cursor starts on *Sell junk*, or the first thing there is to do, and the panel's border turns gold while it's on. Right at the edge of the vendor's items turns the page again, instead of jumping onto the panel

## 1.18.0

New:
- **Controller Forever's bags**: Pocket Goblin now works in CF Bags, Controller Forever's own bag window. Its icons show on the item tiles, in place of CF's coin on grey items. Press Y on an item for **Pocket Goblin: Sells It / Keeps It**, where A puts it on your auto-sell or keep list or takes it off, and on junk for **Pocket Goblin: Destroy**, where A asks and A again destroys it. Start's options have **Open Containers** and **Destroy Cheapest Junk**, which lights the junk and asks first. The same two are chips in the header for the mouse or the touch screen

Fixed:
- **Gamepad navigation in the bags**: with the game's gamepad mode on, moving right into the last column of the combined bags jumped to Pocket Goblin's buttons in the title bar. Now the item slots move as they should, and up from any slot in the top row goes to the nearest of the sort, destroy and open buttons, with left and right between them and down back to the bag. A clicks the one you're on. In the destroy confirmation, A destroys, B cancels and Y flips *Don't ask again*, with the controller's icons next to each

## 1.17.0

New:
- **Warriors and rogues sell drinks**: *Sell outgrown food and drink* now also sells every drink on a warrior or rogue, since they don't use mana, like Enchanted Water on a warrior. Food, food-and-drink combos and buff food are kept as before, conjured water is still never sold, and anything on your keep list stays

## 1.16.0

New:
- **Sell recipes you can't use**: the recipes setting, now *Sell recipes you know or can't use*, also sells soulbound recipes for a primary profession you don't have, like a soulbound Tailoring pattern on an alchemist. Recipes you can trade are still kept, and so are recipes for a profession you have but aren't skilled enough for yet. Cooking, First Aid and Fishing recipes are never sold this way, since anyone can learn those

## 1.15.5

Changed:
- **Conjured food and water count for mages** when selling outgrown food and drink: a mage carrying enough conjured water of the current tier no longer needs a stack of bought or looted water too before lower-level water is sold. Conjured items themselves are still never sold, and other classes work as before

## 1.15.4

Changed:
- **Warns about 18 more addons that sell junk**: OneForAll, ForeverForge, MelloUI, ForeverPlusPlus, XE QoL, WoWBoxer, OpenXP, Quality of Life, SpartanUI, GW2 UI, ConsolePort, Magic Eraser, AutoSellGrey, Forever Simple Junk, Auto Forever, Junk Seller Forever, Junk Seller: Auto-Sell Greys, and Auto Sell Junk and Repair Forever. Each only when its own auto-sell is on, and the warning names the option to turn off

Fixed:
- **No more warning about Scrap, Dejunk or Vendor when they don't sell**: having one of them installed was enough for the warning. Now its auto-sell has to be on

## 1.15.3

Fixed:
- **Profession tools are never junk**: Philosopher's Stone could be sold as white armor, and some newer tools weren't known. No rule sells or destroys a profession tool now: mining picks, blacksmith hammers, skinning knives, engineering tools, enchanting rods, the alchemist's stones, Salt Shaker and Flint and Tinder, plus Thieves' Tools and shaman totems
- **Items that can't be worn no longer count as gear**, even when the game files them as armor or weapons

## 1.15.2

Changed:
- **Make room's tooltip names the price's addon**: when the loot's price comes from the auction house, it says which addon it came from, like *(auction, TradeSkillMaster)*

Fixed:
- **Make room with a reagent bag**: it could destroy junk in your reagent bag, which frees a slot only crafting reagents can use, and the loot still didn't fit. It now destroys junk in a bag that takes the loot: your ordinary bags, or the reagent bag when the loot is a crafting reagent (a herb bag for herbs, and so on)
- **Free bag slots no longer count the reagent bag**, so the low bag space warning and the trash can by your bags go by the slots that take any item. The trash can only destroys junk in those bags
- **Sort bags leaves the reagent bag alone**, instead of trying to move gear into it

## 1.15.1

Fixed:
- **What's new no longer runs out of the window**: after a long break the card listed every update you'd missed, and above the History page and the lists, which don't scroll, it grew past the bottom of the window. Now it shows the newest update, with **Newer** and **Older** to step through the rest; **Got it** still clears them all

## 1.15.0

New:
- **Ask about gear that isn't an upgrade**: soulbound weapons and armor that aren't an upgrade for you wait for your OK on the vendor page, so you sell levelling gear you've replaced with one click. Pawn decides when you have it, otherwise item level does. On the Junk rules page, under Soulbound gear; off unless you turn it on
- **Sell outgrown gear** is its own setting now, next to **Sell gear you can't use**, so you can sell gear your class can't wear and keep gear far below your level, or the other way round. Both start the way your old setting was. Mail or plate you can't wear until 40 counts as gear you can't use; if it's so low you'll have outgrown it by 40, it counts as outgrown too. Gear without a required level is judged by its item level

Changed:
- **Grey items always sell**, even when a keep rule like **Names containing** or **Valuable items** would keep them. Grey gear that's an upgrade for you is still kept
- **Valuable items** is hidden when Auctionator or TradeSkillMaster is installed: **Worth more at the auction house** does its job better
- **Sell recipes you already know** only sells soulbound recipes. Ones you can trade are kept

Fixed:
- **Sell and Sell all on the vendor page** sometimes did nothing until you opened the vendor again. They now sell the items listed, as long as they're still in your bags
- **Make room** didn't show when loot was left in the loot window that Pocket Goblin thought would fit, like a quest item. It now shows whenever the game says your bags are full

## 1.14.0

New:
- **Disenchant icon**: a violet coin with a sparkle on gear whose materials sell for more than the vendor pays, so you know what to disenchant. For gear that isn't soulbound, the materials also have to beat its auction price, since selling it there might pay more. It shows on gear you keep too, but never on gear in an equipment set, so you don't disenchant it by mistake. Each character has its own setting on the Bags page: on for characters with Enchanting, off for the rest. Turn it on for an alt and it shows on gear that isn't soulbound, which you can mail to your enchanter. The tooltip says **worth disenchanting** with the materials' value. Needs Auctionator or TradeSkillMaster; with both, **Price from** decides whose prices count first
- **See the icons on the Bags page**: each icon setting has a small item slot next to it showing the icon on the chest piece you wear, in the corner and size you chose

Changed:
- **Items to disenchant** sells gear whose materials are worth less than its vendor price, when Auctionator or TradeSkillMaster knows the materials' prices. Gear they have no price for is kept, as before. The tooltip of gear kept for disenchanting shows the materials' value
- **Characters without Enchanting** now keep gear that isn't soulbound when its materials are worth more than its vendor price, so you can mail it to your enchanter. Soulbound gear still sells as before
- **Bag icons have a black outline**, so the coin, lock, arrow and the rest stand out from the item's own picture

## 1.13.0

New:
- **Price from**: with both Auctionator and TradeSkillMaster installed, choose whose price counts first for **Worth more at the auction house**, on the Junk rules page. Auctionator's price is the cheapest listing from your last scan, so one overpriced listing could keep junk for the auction house; TradeSkillMaster's is its market value, an average of recent prices. When the addon you chose has no price for an item, the other's is used. Auctionator stays first unless you change it
- **The auction price in the tooltip**: an item kept because it's worth more at the auction house now shows the price it was judged by, and which addon it came from

Changed:
- **Auctionator prices older than a week no longer count**: prices move on, so an item Auctionator hasn't seen in a scan for over 7 days is judged by TradeSkillMaster's price if you have it, and otherwise isn't kept for the auction house
- **Show me** on the What's new card now scrolls to the setting that changed and lights it up for a moment, instead of only opening its page

## 1.12.0

New:
- **What you sold**: the History page has a second view, next to your visits. It adds up everything you sell at vendors (by Pocket Goblin, you or another addon, minus buybacks) by item type or by quality: a bar for each, with its gold, how many items and its share. Below are the items that made you the most; click a type or quality to see its own. Or by **Rule**: which junk rule sold it (grey items, your auto-sell list, white gear, old food and so on), and what you or another addon sold, so you see what each setting earns you. Hover a rule for what it means. On top, **Gold per day** shows the last 14 days as bars: what you sold in gold and the repairs you paid in red; hover a day for its sales, repairs and net, and click it to see what sold that day. Choose today, the last 7 or 14 days or all time, and this character or all characters. The counting starts with the visits your history already holds; Pocket Goblin's sales from before this update show as **Earlier sales** under Rule. Items this version of the game doesn't know, sold on a beta or another version and brought along in a copied WTF folder, are left out
- **Search and fold your visits**: on the History page's Visits view, search for an item or a vendor to see only the visits it's in. Click a visit to fold its items away or open them again; the newest visit starts open, and **Open all** and **Fold all** do every visit at once. Each visit also says how many items it sold
- **Keep what you buy back**: when you buy back an item Pocket Goblin sold for the second time, the vendor panel offers to put it on your keep list, so it stops selling it. **No thanks** stops asking about that item
- **Characters** card on the General page: every character Pocket Goblin keeps history and earnings for. **Forget** one you deleted, or one copied over from another version of the game, and its sales leave the All characters totals. A character that shows up twice because the game renamed its realm gets **Merge into this character**: log on to it and its history, earnings, sales and milestones come together again

Changed:
- The **History** page opens on **What you sold** for the last 7 days; your visits are one click away under **Visits**

Fixed:
- **A renamed realm no longer splits your characters**: when Forever stopped reporting its realm name, Pocket Goblin took every character for a new one, with an empty history and earnings. Characters are now recognised by their game ID too, so they carry on after a rename. Join the halves from before with **Merge into this character** on the General page
- **RestedXP Guides and Cheap Upgrades sell junk too**: Pocket Goblin now warns when their auto-sell is on (**Auto Sell Junk** in RestedXP Guides, **Sell grey items automatically** in Cheap Upgrades), like it does for Leatrix Plus or EllesmereUI. They sell your greys the moment a vendor opens, before Pocket Goblin, so those sales showed as yours in the history
- The vendor panel no longer suggests auto-selling grey items: they're junk by their own rule (**Grey and white items**)

## 1.11.0

New:
- **Tour**: a short tour for new players, in speech bubbles like Fanny Pack's. The first time your bags open, it points at an item with the coin (and Alt+Right-click), the trash can (and its hotkey), the open button and the window; the first time the vendor panel shows, at the panel. Closing the bags or the vendor, or a fight, pauses it until they're back. Play it again with **Show the tour** on the General page or `/goblin tour`
- **What's new**: after an update with new features, one line in chat says what's new, and a card at the top of the window lists it, each point with a **Show me** link to its page, until you press **Got it**. A gold dot marks the pages and settings that changed. Turn the chat line off with **Tell me about new features** on the General page. A first install gets none of it

Changed:
- **Tidier settings**. **Junk rules** starts with what gets sold (grey and white items, food and drink, soulbound gear, recipes), then what's asked about and kept; the Keep list row is gone, as the sidebar has the page. **Bags** has four cards: Bag icons (with Grey out junk next to the coin), Bag buttons (Sort, Open, Trash can), **Destroying junk** (Ask before destroying and the value limit, which also cover the hotkey and Make room, with Make room itself) and Bag space. On **General**, Tell me about new features moved to Chat messages. Nothing changes what it does

Fixed:
- Settings that depend on another (the destroy value limit, the bag warning's free slots, the other junk sellers warning, guild repairs) now dim as soon as you switch that one off, not only when the window is opened again

## 1.10.0

New:
- **Bagnon**: Pocket Goblin now works with Bagnon. Its items get Pocket Goblin's icons (coin, "?" coin, lock, equipment set icon and upgrade arrow, in the corner you choose) and junk is greyed out, in your own bags (not the bank, or another character's bags). The trash can and the open-containers button sit in Bagnon's row of buttons at the top left, next to its bag, sort and search buttons. Bagnon's own sort button is used there instead of Pocket Goblin's

Fixed:
- **Make room** shows whenever your loot doesn't all fit, not only when your bags are completely full: with 1 free slot and 3 items, it used to stay away until you'd looted one. It counts free slots, room on stacks you already carry, and profession bags that take the item (herbs in a herb bag)

Changed:
- On the Bags page, **Show open button** moved up next to the sort button, so it's no longer lost among the trash can's settings

## 1.9.1

Fixed:
- **Baganator**: the trash can and the open-containers button show again. Baganator's latest version (870) stopped placing add-on buttons at the top of the backpack, so they had vanished; they now sit at the bottom, right of Baganator's currency button, with the trash can in the same gold style as the open button

## 1.9.0

New:
- **EllesmereUI bags**: Pocket Goblin now works with EllesmereUI's bag module. Its items get Pocket Goblin's icons (coin, "?" coin, lock, equipment set icon and upgrade arrow, one per item, in the corner you choose), and the trash can and the open-containers button sit in its header, left of EllesmereUI's own icons. EllesmereUI's own sort button is used there instead of Pocket Goblin's
- **EllesmereUI's "Auto Sell Junk"** (in its Quality of Life settings, on unless you turn it off) is now on the list of other addons Pocket Goblin warns about, since two addons selling at once can sell items on your keep list

## 1.8.0

New:
- **Share your lists or your whole profile**: the new **Share** card on the Profiles page exports your auto-sell and keep lists (with your keep words and item types), or the whole profile with all its settings, as a text to copy. Paste it on another account, or give it to a friend. **Import** shows what a pasted text holds before anything changes: lists are added to yours (nothing of yours is removed, and items you've already listed stay as they are), and a whole profile becomes a new profile that this character switches to. Your minimap button position, auto-sell suggestions and list filters aren't part of a shared profile. A text that's cut short or changed is caught and nothing is imported
- **Upgrade arrow** (needs **Pawn**): a green arrow on gear in your bags that Pawn says is better than what you wear, by the scales you use in Pawn, in the same corner as the coin (each item shows one icon: the coin, then the lock, then the equipment set icon, then the arrow, so gear you've set aside on purpose keeps its own icon). Gear you're too low a level for gets no arrow yet. If Pawn's own bag arrows are on, Pocket Goblin leaves the default bags to them. Also a Baganator corner icon. Turn it off on the Bags page, for example if Naowh Forever's bag marks already show upgrades
- **Grey gear Pawn calls an upgrade** is no longer sold or destroyed as junk: it's kept like any other upgrade. Without Pawn, grey gear is still junk
- With the coin icons on, the game's own coin on grey items is hidden everywhere, so a grey Pocket Goblin keeps doesn't look like junk
- The **Upgrades** keep rule uses Pawn too when it's installed, and judges each item by its own stats ("of the Bear" and "of the Eagle" copies can differ). Without Pawn it goes by item level, as before

Changed:
- **Profiles have their own page** again, at the bottom of the settings: switching, creating, copying, sharing and deleting profiles. General now holds only the interface and chat settings
- **White weapons and armor your class can never use**, like plate on a mage, are now sold from level 1 when "Sell white weapons and armor" is on. Before the level you set (10 by default), white gear you can use is still kept, as before

## 1.7.0

New:
- **Repair costs and net profit**: each earnings tile on the History page (this session, today, this character, all characters) now also shows what you spent on repairs and your **net**: everything you sold at vendors minus the repairs you paid yourself, in green or red. Hover a tile for the full breakdown, with what the guild paid for and your **most expensive repair** (for all characters, also whose it was)
- The minimap button's tooltip shows today's repairs
- With the goblin's voice on:
  - **Repair milestones** at 1, 10, 50, 100, 500 and 1,000 gold spent on repairs. Repairs before this version count, without a cheer for the milestones you'd already passed
  - The goblin **groans at big repair bills**, three times your usual one, and makes a fuss when it's a new record
  - Once a day it grumbles when **repairs cost more than you've sold** that day
- **No chat at all**: the chat messages setting has a new choice, **None**. Pocket Goblin then says nothing on its own, not even what it sold or repaired; the History page and the vendor panel still show every sale and repair. It still tells you when you can't afford repairs, and still answers your own commands and clicks
- **Items to disenchant**: on a character with Enchanting, green, blue and purple weapons and armor are kept instead of sold or destroyed, so you can disenchant them, soulbound ones too. Their tooltip says "kept (for disenchanting)". A new switch under **Kept automatically** on the Junk rules page, on by default; it does nothing on characters without Enchanting
- **Ask before selling**: items a junk rule picks (outgrown, unusable or lighter gear) of the quality you choose or better aren't sold on their own anymore. The vendor panel lists them under **Waiting for your OK**, with their value and why, and a **Sell** and **Keep** button each, plus **Sell all**. In your bags they get a coin with a question mark, and the trash can and Make room leave them alone. Choose Green and better, Blue and better (the default) or Epic only at the top of the Junk rules page. Items on your auto-sell list never ask
- **Epics**: the soulbound gear rules can now pick epics too, which always wait for your OK
- **Gear you swap to**: green or better gear you've put on more than once in the last 30 days is kept, like a resistance set or a swap weapon you use without an equipment set. Gear you wore once and replaced, like while levelling, can still be sold. Under **Kept automatically**, on by default. It starts counting from this version
- **Equipment set icon**: items in one of your equipment sets show that set's icon from the Equipment Manager in the coin's corner, so you can see which set they belong to and why they're never sold. Turn it off on the Bags page

Changed:
- The repairs total next to "Recent visits" is gone; it's in the earnings tiles now
- The chat setting's **Off** is now called **Summaries only**, since it always showed what was sold, repaired and bought back. Your choice is kept. `/goblin chat off` now picks None

## 1.6.0

New:
- **Warning about other junk sellers**: if another addon also sells junk when a vendor opens (Naowh Forever, Enhance QoL, Leatrix Plus, ElvUI, Scrap, Peddler and others), the vendor panel shows a warning at the top for as long as both are selling. Hover it to see which addons and the option to turn off in them. While another addon sells junk too, it can sell items on your keep list, and its sales don't show in your history (some not even in the buyback tab). For Naowh Forever, Enhance QoL, Leatrix Plus and ElvUI it only warns when their selling is actually turned on. With the vendor panel off, it's said in chat instead. Turn the warning off on the Vendor page

## 1.5.2

Fixed:
- The **Open** button no longer sells or hands over a container when a vendor, bank, guild bank, trade, mail or auction window is open: it asks you to close that first
- Cancelling the destroy confirmation after clicking **Make room** no longer loots everything later on its own
- The chat note about items kept for their auction price now knows when your copy is soulbound (and so sells)

Changed:
- Faster junk checks: the keep rules (upgrades, auction prices and the rest) now only run for items a junk rule would sell, instead of for everything in your bags

## 1.5.1

Changed:
- **Make room** loots the most valuable item first: quest items, then the item worth most, at a vendor or (with Auctionator or TradeSkillMaster) at the auction house. Its tooltip shows both the junk it destroys and the item that gets the slot
- With your bags still full and no junk left that it may destroy, the Make room button stays greyed out instead of disappearing, and its tooltip says why
- **Auction prices** now go by profit: an item is kept when it earns at least a set amount more at the auction house than at a vendor, after the auction house's 5% cut. 10 silver by default (Junk rules, Kept automatically). This replaces the multiplier, so cheap things like an empty vial, worth 1c at a vendor and 17c at auction, sell again
- Putting an item on the auto-sell list that the auction rule keeps now says so in chat
- In the Make room tooltip and its choice of what to loot first, grey items count at their vendor price, and prices from the auction house are marked "(auction)"

Fixed:
- The **Make room** button now also shows up when the loot window holds several items. It moves above the loot window when there's no room below it, and `/goblin debug` says why it's shown or not

## 1.5.0

New:
- **Import lists from another profile**: on the Profiles card, add another profile's auto-sell and keep lists to yours without changing your settings. Items already on one of your lists stay as they are
- An **empty auto-sell or keep list** offers to import from your other profiles that have items on that list, showing how many each has
- **Make room**: when your bags are full, the loot window gets a button that destroys your cheapest junk and loots, in one click. It uses the trash can's junk, confirmation and value limit, and can be turned off on the Bags page
- New junk rule, **armor lighter than yours**: soulbound cloth, leather and mail lighter than the heaviest armor you can wear, like leather on a warrior. Bind-on-equip pieces are left alone for the auction house (off by default)
- New junk rule, **recipes you already know** (off by default)
- **Upgrades are protected**: gear with a higher item level than what you wear in its slot, or that would fill an empty slot, is never sold or destroyed (unless it's on your auto-sell list). Gear your class can't use and armor lighter than yours don't count. On by default
- **Auction prices**: with Auctionator or TradeSkillMaster installed, items worth at least twice their vendor price at the auction house are kept, also when they're on your auto-sell list, since prices change. Grey items always sell. Choose how much more under Kept automatically
- **Open containers**: while you carry clams, sacks of loot or other containers, a button next to the trash can opens the next one with each click, with a count. Also a hotkey. Locked boxes are skipped

Changed:
- **Tidier options**: shorter descriptions throughout. On the Junk rules page, your own keep rules and the ones Pocket Goblin applies by itself (quest gear, upgrades, valuable items, auction prices) are now separate cards. The Bags page is grouped into Bag icons, Bag buttons and Full bags
- Scrolling the options with the mouse wheel no longer gets caught by a slider the pointer passes over. To change a slider with the wheel, stop for a moment over it first
- The Profiles card now says that the keep list is part of a profile too, and that resetting a profile empties both lists

## 1.4.2

New look:
- The **logo** has a deep navy background instead of white, so the goblin and his gold stand out. The settings and welcome windows use it too

## 1.4.1

Changed:
- The **auto-sell and keep hotkeys only add** an item to their list. Pressing one again on an item that's already there leaves it on the list (and says so), instead of taking it off. The other hotkey still moves an item between the lists; to take an item off a list, use the Alt+Right-click menu

## 1.4.0

New:
- **Hotkeys** to put the item under your mouse on the auto-sell list or the keep list, without the Alt+Right-click menu. Set them in the game's Key Bindings, under Pocket Goblin. Press the key again to take the item off the list
- A **hotkey to destroy the cheapest junk**, the same as clicking the trash can (it asks first unless you've turned that off)

## 1.3.0

New look:
- **New logo**: a goblin peeking out of a pot of gold, in full colour in the settings window and the welcome window
- The vendor panel, minimap button and AddOns list use a gold version of the new logo
- The goblin's mood faces are bigger and clearer, and sit next to its mood under the settings title

## 1.2.1

Fixed:
- In separate bags, the trash can no longer covers the "Backpack" title; it sits next to the bag icon
- The trash can on the default bags is always gold, like the sort button and the bag's title

## 1.2.0

New:
- **Sort bags** button on the default bags (and `/goblin sort`): stacks and sorts everything in your bags, hearthstone first and junk last

## 1.1.0

New:
- **Buy back all** button on the vendor panel
- **Auto-sell suggestions**: sell the same item yourself three times and the vendor panel offers to put it on the auto-sell list
- The Pocket Goblin window can be **resized** (drag the bottom-right corner) and remembers its size and position. On small screens it shrinks to fit

Simpler:
- One **Chat messages** setting (Goblin, Plain or Off) replaces the chat, goblin voice and milestone switches. `/goblin chat` switches between them
- One rule for **soulbound gear you can't use or have outgrown** replaces the two separate rules. If either was on, the combined rule is on
- Fewer pages: **Quest gear** is now a tab on the Keep list page, **Destroy** moved to Bags, and **Profiles** moved to General
- The vendor panel always lists your own sales for buyback too

Safer:
- The cheap white items rule no longer sells class reagents (Ankh, Flash Powder...), weapons, armor, fishing poles, shirts or tabards
- Profession and class tools such as Thieves' Tools, Flint and Tinder and enchanting rods are never sold

Fixed:
- Long descriptions in the sidebar wrap instead of being cut off

## 1.0.1

- Fixed the version in the window header showing as "vv1.0.0"

## 1.0.0

First public release.

- Sells grey items, white gear from level 10, outgrown food and drink, and anything on your auto-sell list
- Optional rules for cheap white items and soulbound gear you can't use or have outgrown
- Keep list, plus "always keep" rules by name, item type and value; quest gear and equipment sets are protected
- Vendor panel with a Sell junk button and buyback
- History of vendor visits with sales, buybacks and repairs, and earnings tracking
- Destroy button for the cheapest junk, bag space warning, coin and lock icons (default bags and Baganator)
- Auto-repair, profiles, and a goblin with moods, a voice and milestones
