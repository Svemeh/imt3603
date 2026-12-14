# Corked! — Group Submission

**Course:** IMT3603  
**Team:** Godly Games

## Team members

- Espen Gamst
- Fredrik Hangaard
- Jesper Storm Halvorsen
- Lukas Veidahl
- Sverre Mæhlum
- Tobias Larsen

## Submission links

- [Gameplay video](https://youtu.be/u42J1XF2Ps4)
- [Game Design Document](GDD.md)
- [Development log and retrospectives](DEVLOG.md)
- [Godot project](corked!/)
- [Main repository](https://github.com/Svemeh/imt3603)
- **Other connected repositories:** None
- **Individual submissions:** We delivered the individual submissions in Inspera.

## About the game

Corked! is a chaotic couch co-op production game for two to four friends running a small Italian winery. Sharing one screen, players harvest grapes, stomp them into juice, ferment it, bottle the wine, and load crates onto the delivery truck before time runs out.

The fun comes from trying to keep production moving while getting in each other’s way. Players rush between stations, crash into teammates, drop resources, and create spills that turn an organised plan into a scramble. Every part of the production chain depends on the others, so communication and teamwork matter—especially when the clock is ticking and someone is still carrying the barrel everyone needs.

With its warm visual style and increasingly hectic rounds, Corked! is designed for friends sitting together, laughing at mistakes, and celebrating when they somehow get the delivery out in time.

## Development process

### Choosing and working with Godot

We developed Corked! in Godot 4.7.2. Sverre guided the technical choice, and Godot was also suggested by our teacher, Simon. We were interested in learning an engine that was new to several of us and that we saw as an engine with growing adoption.

One of Godot's main strengths for our group was the separation between scenes, scripts, and 3D assets. We could work on a station, interface element, or model as a defined part of the project and then connect it to the rest of the game. This helped us divide responsibilities and develop different features in parallel. The structure was useful both for organising work and for understanding how individual parts contributed to the complete game.

However, separate features still depended on shared scenes and gameplay systems. A feature working on its own branch did not guarantee that it would work correctly after integration. Scene-file merge conflicts were particularly difficult because resolving the text conflict also required checking that the resulting scene still behaved correctly in Godot.

Model importing was another source of frustration. Some imports appeared to hang, which interrupted the process of bringing visual assets into the game. This mattered because the look of the game was a major part of our vision, and models needed to be checked in the actual scene rather than only in the asset-creation tool.

Overall, Godot's structure supported our division of work well. Our experience also showed that a modular engine does not remove the need for communication, integration checks, and testing in the complete game.

### Planning and communication

Throughout development, we held planned meetings at school with the whole group. We discussed what had been completed, what had gone well or badly, how teamwork was functioning, and what we needed to do next. We used these meetings to review our issue board and product backlog and give members concrete tasks.

GitHub Issues and a GitHub project board formed our everyday planning system. We used a Kanban workflow to track planned work, assignments, and completed implementation before review and merging. The board gave us a shared overview of the project and helped turn broad ideas into tasks that someone could take responsibility for.

We had areas of responsibility, but these were not exclusive ownership boundaries. Fredrik and Jesper mainly worked on design and the game's visual direction. Fredrik also worked on models and player characters. Espen mainly worked on the UI, while Tobias, Sverre, and Lukas mainly worked on the core interactables. Sverre provided technical oversight, checked that branches and merges were handled correctly, and took a leading role in resolving problems affecting main. Everyone contributed code and worked across different parts of the project.

Working alongside each other made it easier to ask questions and reach decisions as a group. We also spent a weekend working together at one member's cabin. Having uninterrupted time together, with shared meals and development sessions, helped us make progress and strengthened the group dynamic.

Two recurring process problems were waiting for pull-request reviews and uncertainty about which issue to take next. We responded by reviewing more frequently and using meetings to clarify priorities and responsibilities. This helped us recognise that review and task preparation needed attention alongside implementation.

### Version control and review

We used a strict Git and GitHub workflow. Every task received its own issue and branch. Main was protected against direct pushes, and changes went through a pull request reviewed by at least one other group member before merging.

Reviews included checking the code changes and running the game to confirm that the feature worked. Reviewers also looked for unexpected behaviour or visual problems. This was important because the game combined code, scene configuration, models, and interface elements: reading the script alone could not confirm that everything was correctly integrated.

Merge conflicts occurred when people worked on different aspects of the game that affected shared files. Resolving these conflicts taught us that version control is part of collaborative development, rather than simply a way to store finished work. We needed to understand how changes interacted and verify the merged result in the engine.

The main weakness in this workflow was review availability. A completed feature could wait while another member was occupied with their own task. Reviewing pull requests more often improved the flow, but we would make review responsibilities more explicit from the beginning in a future project.

### Playtesting and iteration

Our main testing method was playing the game. We tested features ourselves after they were considered functional, checking them as part of the overall experience. This helped us find both technical errors and problems with how the game felt to play.

We also invited people outside the group to play. We observed their sessions, noted where they struggled, and used those notes to guide fixes. Watching new players was valuable because our familiarity with the production chain could hide problems that were obvious to someone encountering the game for the first time.

One clear finding was that players struggled to identify where barrels should be placed. This led to clearer markers at placement points and contextual interaction prompts. Other feedback concerned where to go at the start, how the production steps connected, and where finished crates should wait before the truck opened. These findings informed the tutorial and destination indicators.

Further testing also exposed problems in the guidance itself, including overlapping prompts and duplicate markers. We adjusted these so that guidance would be brief, relevant to the current situation, and suitable for a shared couch co-op screen. The process showed us that adding instructions is only part of the solution: the instructions also need to be tested during real play.

### How we used the GDD

We mainly used chapter 1 of the [Game Design Document](GDD.md) to define the task, game concept, scope, and intended experience. Establishing this shared understanding early was helpful because it gave us a common direction for the gameplay and visual design.

We did not use the full GDD as a continuously maintained design document. We understood the course instructions as not explicitly requiring us to continue filling it out, and our everyday work had developed a good flow through the issue board and group discussions. Since we often worked alongside each other, we could ask questions and agree on decisions directly.

This approach worked well for immediate coordination, but it also meant that the GDD was not a reliable record of every later decision or of the final implementation. Some content represents plans rather than the finished game. The issue board, pull requests, and development discussions became our main means of coordinating ongoing work.

In a future project, we would keep a smaller design document current alongside the board. It could record significant decisions and changes to scope without duplicating every task. This would preserve the benefits of our direct communication while making it easier to recover why a decision was made.

### Use of AI

We used Claude and ChatGPT for suggestions, visual design exploration, debugging, and ideas. AI-generated visual representations helped us discuss possible directions, while debugging assistance helped us investigate errors. 

Some of the 3D models in the game were made with AI. We used structured prompts in ChatGPT to create visual references based on what the team had agreed about the game, turned these into 3D models with Meshy AI, and adjusted them in Blender where needed before importing them into the project.

We evaluated changes through our normal development workflow: reviewing the changes and playing the game to check the result. A suggestion still needed to fit our intended design and work with the existing project. The team remained responsible for deciding what to include and for checking the integrated result.

### Group reflection

Our biggest success was the teamwork that developed around a shared vision. We were motivated by the same idea and enjoyed seeing separate contributions become a complete game. The visual direction, gameplay implementations, and project workflow all benefited from that cooperation.

The most useful lesson was that team development requires active coordination throughout the project. Clear tasks, regular meetings, and protected main helped, but they needed to be supported by timely reviews and integration testing. Working together was also one of the most enjoyable parts of the course, especially when we could make progress and solve problems in the same room.

If we started again, we would review pull requests more frequently and make the next priorities clearer so members spent less time waiting or wondering what to do. We would also reserve more time for code cleanup, remove temporary debug output, and use Godot's `##` documentation comments more consistently to explain functions and improve navigation in the code. These changes would make the project easier to understand and maintain as it grew.

# Code claim

| File (`corked!/src/`) | Responsible for | Fredrik | Lukas | Sverre | Tobias | Espen | Jesper |
|---|---|---|---|---|---|---|---|
| ../player_manager.gd | Player slots, join/leave, per-device input mapping | | | All | | | |
| audio/menu_music.gd | Menu music that keeps playing across scene changes | | | | All | | |
| editor_safe_multimesh.gd | Workaround for a Godot MultiMesh reload bug | | | | | | All |
| fermentation_settings.gd | Global fermentation values that modifiers can change | | All | | | | |
| game.gd | Main game loop: rounds, money, quota, HUD, tutorial | Touched | Some | Some | Some | Half | Touched |
| game_camera.gd | Fits the camera to the window size | | | | | | All |
| game_stats.gd | Run stats for the game over screen | | All | | | | |
| interactables/automatic_door.gd | Door that opens and closes, with a doorway check | | | All | | | |
| interactables/barrel_stack.gd | Barrel stack to take barrels from and return them to | Most | | Some | | | |
| interactables/bottlingstation.gd | Wine to bottles in crates, breakdown and repair | | Touched | Touched | All | | |
| interactables/crate_table.gd | Table where crates wait before the truck | | Touched | | All | | |
| interactables/delivery_zone.gd | Truck cargo area, places crates and counts bottles | | | Some | Most | | |
| interactables/deliveryman.gd | Driver: opens the truck, sends the delivery, drives off | | | Some | Most | | |
| interactables/fermentation_station.gd | Fermentation: pressure minigame with skill checks | | All | | | | |
| interactables/grapevine.gd | Grapevine: harvest grapes, regrowth | | Some | Half | Half | | |
| interactables/hammer_shelf.gd | Shelf where the hammer is kept | | | | All | | |
| interactables/interactable.gd | Base class for all interactable objects | | Some | Most | | | |
| interactables/pressure_plate.gd | Plate that opens doors while a player stands on it | | | All | | | |
| interactables/stomping_station.gd | Grape stomping into juice in a barrel | Some | Touched | Some | Half | | |
| items/barrel.gd | Barrel: juice/wine amount, liquid visuals | Some | Most | Touched | Some | | |
| items/broom.gd | Broom for sweeping up spills | | All | | | | |
| items/grape.gd | Grape item | | Some | | Most | | |
| items/hammer.gd | Hammer for repairs, returns to the shelf by itself | | | | All | | |
| items/item.gd | Base class for items (pickup/drop/spill) | | Half | Touched | Half | | |
| items/wine_box.gd | Crate with bottle slots | | Some | Some | Most | | |
| menus/credits_menu.gd | Credits screen | | | Half | | Half | |
| menus/game_over.gd | Game over screen with stats | | All | Touched | | | |
| menus/how_to_play.gd | How to play guide (menu and pause overlay) | | | | | All | |
| menus/lobby_menu.gd | Lobby: players join before the game | Some | Touched | Most | Touched | Some | |
| menus/main_menu.gd | Main menu | | | Touched | Touched | Most | |
| menus/menu_navigator.gd | Controller/keyboard navigation in menus | | | All | | | |
| menus/player_slot.gd | Lobby slot with character preview | Most | | Touched | | Some | |
| menus/settings_menu.gd | Settings: volume, fullscreen | | | Some | | Most | |
| modifiers.gd | Upgrades/modifiers between rounds (buff/debuff) | | | All | | | |
| player.gd | Player: movement, animation, carrying, interaction, collisions | Half | Some | Half | Touched | Touched | |
| spill.gd | Wine spill: slippery, cleaned with the broom | | All | | | | |
| ui/fermentation_window.gd | Fermentation minigame popup (draws the gauge) | | All | | | | |
| ui/hud.gd | HUD: money, quota, timer, player badges | | Touched | | Touched | Most | Some |
| ui/player_badge.gd | Player badge with portrait in the HUD | | | | | All | |
| ui/repair_window.gd | Repair popup for the bottling station | | | | All | | |
| ui/round_timer.gd | Round timer | | All | Touched | | | |
| ui/round_transition.gd | Screen between rounds (results, modifier choice) | | | Most | Touched | Some | |
| ui/station_window_manager.gd | Shows and hides station popups per player | | Touched | Touched | | Most | |
| ui/station_window_mount.gd | Mounts popup UI onto a station in 3D | | | | | All | |
| ui/stomp_window.gd | Stomping popup (mash/juice bars, feet) | | | | All | | |
| ui/tutorial_guides.gd | In-game tutorial prompts per player | All | | Touched | | | |
| ../tests/tutorial_guides_smoke.gd | Smoke test for the tutorial | All | | | | | |
