# Changelog

## [3.2.0](https://github.com/miyankooo/SocialShortcuts/compare/v3.1.0...v3.2.0) (2027-01-01)


### Features

* the settings are a page of the game's own settings list, and picking Command frees it on macOS ([c983d2b](https://github.com/miyankooo/SocialShortcuts/commit/c983d2b552ad4bc95191ac03a05598c5256de40e))

## [3.1.0](https://github.com/miyankooo/SocialShortcuts/compare/v3.0.1...v3.1.0) (2027-01-01)


### Features

* the settings light up on hover, a click on a row ticks it and the addon menu entry has a tooltip ([8ddf8be](https://github.com/miyankooo/SocialShortcuts/commit/8ddf8be7bed01ab60e3bc6f10dcc3e1964044395))

## [3.0.1](https://github.com/miyankooo/SocialShortcuts/compare/v3.0.0...v3.0.1) (2026-12-14)


### Bug Fixes

* guard secret Group Finder fields during chat messaging lockdown ([fc62756](https://github.com/miyankooo/SocialShortcuts/commit/fc62756d28a84acc0d3c3c677156209877534731))

## [3.0.0](https://github.com/miyankooo/SocialShortcuts/compare/v2.2.0...v3.0.0) (2026-12-04)


### ⚠ BREAKING CHANGES

* the addon's own whisper tab is gone. Whisper in New Tab now sets the game's New Whispers option, so it applies to every whisper. The focus and target of target frames no longer take shortcuts.

### Features

* shortcuts work on Recent Allies, community rosters, community applicants and Battle.net names in chat ([42d15e1](https://github.com/miyankooo/SocialShortcuts/commit/42d15e1530249f5c515c123997b9c03fd6cf3b1a))
* Whisper opens the game's own chat box through a player link, so chat stays untainted ([42d15e1](https://github.com/miyankooo/SocialShortcuts/commit/42d15e1530249f5c515c123997b9c03fd6cf3b1a))


### Bug Fixes

* Invite on a Battle.net friend with several game accounts reaches their WoW character in this game ([42d15e1](https://github.com/miyankooo/SocialShortcuts/commit/42d15e1530249f5c515c123997b9c03fd6cf3b1a))
* the secret guard asks canaccessvalue, so a secret name never reaches a comparison ([42d15e1](https://github.com/miyankooo/SocialShortcuts/commit/42d15e1530249f5c515c123997b9c03fd6cf3b1a))

## [2.2.0](https://github.com/miyankooo/SocialShortcuts/compare/v2.1.0...v2.2.0) (2026-11-24)


### Features

* the settings page gives Whisper, Add WoW Friend and Invite their own sections ([ecab07f](https://github.com/miyankooo/SocialShortcuts/commit/ecab07fff1e7928898c77ba12beee18a69c35de2))
* Whisper on a name in chat opens a whisper tab for that player ([0f3ff55](https://github.com/miyankooo/SocialShortcuts/commit/0f3ff55565146e484205a9823d80c454d771209a))


### Bug Fixes

* Add WoW Friend sends its request through the game's own confirmation ([1c3a863](https://github.com/miyankooo/SocialShortcuts/commit/1c3a8630614aa3740f3d79362af097758ee22b0c))

## [2.1.0](https://github.com/miyankooo/SocialShortcuts/compare/v2.0.0...v2.1.0) (2026-11-21)


### Features

* Add WoW Friend sends the clicked player a WoW Friend request ([b0b451e](https://github.com/miyankooo/SocialShortcuts/commit/b0b451ee4a11304335511fb28181f0020f0983b4))

## [2.0.0](https://github.com/miyankooo/SocialShortcuts/compare/v1.3.2...v2.0.0) (2026-11-19)


### ⚠ BREAKING CHANGES

* Add Friend and the party and raid frame shortcuts are removed.

### Features

* Social Shortcuts only whispers and invites, on names and the target and focus frames ([6fbd93b](https://github.com/miyankooo/SocialShortcuts/commit/6fbd93bfbb458fb02f618c31a10ba83412b904c0))

## [1.3.2](https://github.com/miyankooo/SocialShortcuts/compare/v1.3.1...v1.3.2) (2026-11-18)


### Bug Fixes

* Modifier clicks on chat names always run, even with the cursor resting on the name ([1cc1e19](https://github.com/miyankooo/SocialShortcuts/commit/1cc1e19a9f68235440e2ccc4bb712fa6a75ee5b1))

## [1.3.1](https://github.com/miyankooo/SocialShortcuts/compare/v1.3.0...v1.3.1) (2026-11-17)


### Bug Fixes

* Add Friend sends a WoW Friend request where character friends are turned off ([286e461](https://github.com/miyankooo/SocialShortcuts/commit/286e461bf1d2a7694a3eaf16bf7c537f7d8355ca))
* Invite and Add Friend clicks on a chat name no longer open a whisper box ([cad8d14](https://github.com/miyankooo/SocialShortcuts/commit/cad8d144b322a668c9ad0baa7f250e88beb33b2b))
* Invite and Add Friend clicks on a chat name switch the window's links off, so no whisper opens ([05a648f](https://github.com/miyankooo/SocialShortcuts/commit/05a648f541ec9598e567337bc7545bc12c5f689f))

## [1.3.0](https://github.com/miyankooo/SocialShortcuts/compare/v1.2.0...v1.3.0) (2026-11-13)


### Features

* /ssc help lists the commands and /ssc intro shows the welcome line again ([95a8566](https://github.com/miyankooo/SocialShortcuts/commit/95a8566f659512dd4457a144ff8efe228f415d85))
* the welcome line says first what Social Shortcuts does, then where to choose your keys ([cdb6601](https://github.com/miyankooo/SocialShortcuts/commit/cdb66015e71a265198ccc698c967af47c791c725))


### Bug Fixes

* chat lines start with a gold [Social Shortcuts], like the game's own chat links ([b3e10aa](https://github.com/miyankooo/SocialShortcuts/commit/b3e10aa6bd3469a41a0f32936a0f3e3ea75acc50))
* Invite asks to join only the player you invited, never someone else who is already in a group ([99ecc14](https://github.com/miyankooo/SocialShortcuts/commit/99ecc14c35105b6bf91dfc5ca3045a682c66ade3))
* Shortcut clicks on chat names no longer open a whisper after you let go of the key or new chat moves the name ([92a03b4](https://github.com/miyankooo/SocialShortcuts/commit/92a03b4a04eb3f387a82d025caafb63b517e5376))

## [1.2.0](https://github.com/miyankooo/SocialShortcuts/compare/v1.1.0...v1.2.0) (2026-11-08)


### Features

* The welcome line on first login links straight to the settings to choose your keys ([0d6bf47](https://github.com/miyankooo/SocialShortcuts/commit/0d6bf47d195ffb65cfbeeee7c1a0f1f9198f8895))

## [1.1.0](https://github.com/miyankooo/SocialShortcuts/compare/v1.0.0...v1.1.0) (2026-11-08)


### Features

* Invite Asks to Join sits right under Invite in the settings and explains when it applies ([64a4b87](https://github.com/miyankooo/SocialShortcuts/commit/64a4b87d1ac057be024d7b527ccd14f50cb28798))
* Shift is no longer a shortcut key, so Shift-click on a name in chat keeps the game's insert name and /who ([64a4b87](https://github.com/miyankooo/SocialShortcuts/commit/64a4b87d1ac057be024d7b527ccd14f50cb28798))
* Starting keys: Option whispers, Control adds a friend and Command invites on the Mac, Ctrl whispers and Alt invites on Windows ([64a4b87](https://github.com/miyankooo/SocialShortcuts/commit/64a4b87d1ac057be024d7b527ccd14f50cb28798))
* The settings page explains at the top how the shortcut keys work ([64a4b87](https://github.com/miyankooo/SocialShortcuts/commit/64a4b87d1ac057be024d7b527ccd14f50cb28798))


### Bug Fixes

* Shortcut clicks on chat names no longer open a whisper next to the shortcut ([64a4b87](https://github.com/miyankooo/SocialShortcuts/commit/64a4b87d1ac057be024d7b527ccd14f50cb28798))

## 1.0.0 (2026-11-06)


### Features

* Invite asks to join a grouped player while you are alone, and suggests the player to your leader when you can't invite ([889fb68](https://github.com/miyankooo/SocialShortcuts/commit/889fb681cc0a33b66d100b9bdbd315d2a70b70d8))
* Invite Asks to Join setting to turn off asking to join ([889fb68](https://github.com/miyankooo/SocialShortcuts/commit/889fb681cc0a33b66d100b9bdbd315d2a70b70d8))
* On the Mac the first load turns off Command left click as right click, so Command works as a key ([889fb68](https://github.com/miyankooo/SocialShortcuts/commit/889fb681cc0a33b66d100b9bdbd315d2a70b70d8))
* Shortcut clicks on chat names run only the shortcut and no longer open a whisper ([889fb68](https://github.com/miyankooo/SocialShortcuts/commit/889fb681cc0a33b66d100b9bdbd315d2a70b70d8))
* Starting keys follow reach from WASD: Option whispers, Command invites and Shift adds a friend on the Mac ([889fb68](https://github.com/miyankooo/SocialShortcuts/commit/889fb681cc0a33b66d100b9bdbd315d2a70b70d8))


### Bug Fixes

* Settings rows have the same spacing as the game's own settings ([889fb68](https://github.com/miyankooo/SocialShortcuts/commit/889fb681cc0a33b66d100b9bdbd315d2a70b70d8))
* Windows no longer offers the Windows key, which opens the Start menu ([889fb68](https://github.com/miyankooo/SocialShortcuts/commit/889fb681cc0a33b66d100b9bdbd315d2a70b70d8))
