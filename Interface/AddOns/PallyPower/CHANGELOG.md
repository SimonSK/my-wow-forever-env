# PallyPower Classic

## [v1.6.14-classic](https://github.com/AznamirWoW/PallyPower/tree/v1.6.14-classic) (2026-11-30)
[Full Changelog](https://github.com/AznamirWoW/PallyPower/compare/v1.6.13-classic...v1.6.14-classic) [Previous Releases](https://github.com/AznamirWoW/PallyPower/releases)

- Merge pull request #51 from barith/fix/tbc-anniversary-buff-buttons  
    Fix TBC Anniversary Greater Blessing clicks and Forever leakage  
- Fix TBC Anniversary Greater Blessing clicks and Forever leakage  
    - Restore Greater Blessings on player-button left click: only Forever falls back to a normal blessing when no Greater is available.  
    - Reword the class-button no-target warning so it reports ineligible targets instead of implying the Greater Blessing is unknown.  
    - Stop Forever aura durations from being written into saved variables on TBC/Wrath.  
    - Hide the Forever-only Auto Buff Buff Duration toggle from non-Forever clients.  
