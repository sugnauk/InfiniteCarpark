# Motorway Tycoon interface playbook

Reviewed public game implementations and navigation guidance before redesigning the shop. The new layout and artwork are original to Motorway Tycoon.

| Reference | Observed pattern | Motorway Tycoon implementation |
|---|---|---|
| [Kittens Game resource and game panels](https://github.com/nuclear-unicorn/kittensgame/blob/master/index.html) | Resource information occupies a dedicated panel alongside the active screen. | Cash remains visible in the build shop. The station dashboard keeps current income separate from the sign bonus and the next purchase target. |
| [Antimatter Dimensions tab state](https://github.com/IvarK/AntimatterDimensionsSourceCode/blob/master/src/core/tabs.js) | Related systems use subtabs, and reopening a section remembers where the player was. | Station, Build and Manage anchor the core loop. The build shop groups its inventory and remembers the last category and affordability filter in the local station save. |
| [OpenTTD vehicle purchase interface](https://github.com/OpenTTD/OpenTTD/blob/master/src/build_vehicle_gui.cpp) | The purchase window separates filtering and selection from the details and purchase action. | Name search, categories and affordability limit the inventory. Selecting a card opens a persistent detail panel showing cost, capacity and requirements. Construction then previews and confirms an actual site. |
| [Material navigation bar guidance](https://github.com/material-components/material-components-android/blob/master/docs/components/BottomNavigation.md) | Compact screens place a small set of labelled destinations at the bottom. | Portrait uses three labelled icon buttons at the bottom. Landscape uses those same destinations in its top toolbar. The shop has its own explicit Back to map control. |

## Implemented improvement list

1. Move the employee to the shoulder beside the motorway. Replace the repeated sway with four original sign-trick poses inspired by roadside sign spinning. The board foreshortens during the helicopter, sweeps a figure eight, passes across the waist, then leaves the hands and is caught on the pop toss. Integrate knee bend, weight shifts, hand tracking, and a smooth lift and return.
2. Give the character and sign control the same hold or toggle behaviour. Keep keyboard and touch support. Reduced motion shows a raised stationary board, and releasing or interrupting input clears demand immediately.
3. Give the station a consistent Station / Build / Manage structure. Separate business browsing from roadwork and other construction tools. Keep map activity visible and preserve the existing full-window scene.
4. Replace the paged build list with illustrated rows, six categories, search and an affordable-only filter. Sort by initial price, mark installed upgrades, preserve the browsing category, and update price availability while the simulation runs.
5. Put dimensions, road-frontage rules, benefits, capacity, and landmark instalments in the detail panel instead of long card labels. A dedicated action starts placement or buys a direct upgrade. Selecting and browsing a row does not debit the wallet.
6. Make both desktop and portrait construction preview a selected site before confirmation. Preserve overlap, connectivity and affordability checks, and add the desktop shortcuts B for shop, R for rotation, Enter to confirm a valid site, and Escape to close the shop or cancel a placement.
7. Present a next investment target between receipts. Show the actual shortfall, keep discovery messages concise, and keep the return receipt and Tow all action visible when they are relevant.
8. Expose the full business ledger from Manage. Each entry can be inspected for sales, available capacity and demand. Long station inventories stay accessible beyond the dashboard's first few rows.
9. Verify new and continuing sessions, touch selection and cancellation, desktop keyboard and mouse, placement, starter balance, old save data and developed commercial saves before release.

## Forecourt and starter shop

- OpenTTD links station locations with capacity and operating information. The parking office uses a live summary, rows that locate each parking area, and a towing action. The alignment grid appears during construction. [OpenTTD station windows](https://github.com/OpenTTD/OpenTTD/blob/master/src/station_gui.cpp)
- Mindustry groups build tiles by category in a scrollable gallery. Motorway Tycoon uses an illustrated gallery, a Starter offers filter, and a detail panel with an affordability bar. [Mindustry placement controls](https://github.com/Anuken/Mindustry/blob/master/core/src/mindustry/ui/fragments/PlacementFragment.java)
- Godot illustrates how scaling affects pixel art. The map and gallery use nearest-neighbour sampling for sprites in both portrait and landscape. [Godot’s multiple-resolution guide](https://docs.godotengine.org/en/stable/tutorials/rendering/multiple_resolutions.html)

The optional Setup panel links straight to the relevant controls. The five one-time starter offers cost £63 together. With a £60 wallet and the first completed petrol sale in the 30-second payout, a fresh station can fund all five with the sign down. The first fit-out for each of the three starter shops costs £3–£5 and adds capacity and 0.5 cars/min of demand.
