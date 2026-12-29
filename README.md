# robotControl iOS

Native SwiftUI companion app for **FR3 Dual-Arm**, **myCobot 320 Pi**, and **SO-101** in the minimalist black **LarsHetzelLabs** theme.

## Open & Run in Xcode

```bash
open ~/Developer/robotControl-ios/RobotControl.xcodeproj
```

1. Select the **RobotControl** target → **Signing & Capabilities** → choose your **Team** (your Apple Developer account).
2. Choose an **iPhone Simulator** or your connected **iPhone** at the top of Xcode.
3. Press **Run (`Cmd + R`)**.

## Features (v1)

- **Overview:** Status cards for all 3 robots (`FR3 Dual-Arm`, `myCobot 320 Pi`, `SO-101`)
- **Detail Control:** Live joint angles (`J1–J6`), **Connect (Sim) / Disconnect**, **Home**, **Stop**, adjustable jog speed, and **Hold-to-Jog (+/-)** buttons
- **Permanent `STOP ALL` Bar:** Always visible at the bottom across all tabs
- **Demo Mode:** Enabled by default so you can explore and learn SwiftUI without a running Mac
- **Wi-Fi Mode:** Switch off Demo Mode in **Settings**, enter your Mac's LAN IP, and tap **Test Connection**

## Files

| File | Purpose |
| :--- | :--- |
| `RobotControl/RobotControlApp.swift` | App entry point & tab shell |
| `RobotControl/Models.swift` | Data models (`RobotID`, `RobotStateSnapshot`, `AppTheme`) |
| `RobotControl/RobotStore.swift` | State management, Demo simulation & HTTP API client |
| `RobotControl/OverviewView.swift` | Station cards overview |
| `RobotControl/RobotDetailView.swift` | Joint bars & Hold-to-Jog controls |
| `RobotControl/SettingsView.swift` | Demo toggle, Mac LAN IP & connection test |
| `RobotControl/Components.swift` | Shared `BrandHeader`, `StatusPill` & `StopAllBar` |
