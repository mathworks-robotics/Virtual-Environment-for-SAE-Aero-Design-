# Virtual Environment for SAE Aero Design

[![View on File Exchange](https://www.mathworks.com/matlabcentral/images/matlab-file-exchange.svg)](https://www.mathworks.com/matlabcentral/fileexchange/184242-virtual-environment-for-sae-aero-design)
[![Open in MATLAB Online](https://www.mathworks.com/images/responsive/global/open-in-matlab-online.svg)](https://matlab.mathworks.com/open/fileexchange/v1?id=184242)

## Overview

A MATLAB and Simulink environment for SAE Aero Design teams to model their aircraft, fly with an RC controller or joystick, analyze flight performance, and prepare challenge submissions.

The six-degree-of-freedom model combines aircraft geometry, mass, aerodynamics, propulsion, and environment conditions. Teams can choose from eight environment presets or define custom conditions.

<img src="Images/SimulinkModel.png" alt="SAE Aero Design Simulink model" width="850"/>

## Key Features

- Aircraft-data setup using an Excel template or DIGITAL DATCOM.
- Design validation for Regular, Advanced, and Micro classes.
- Calibrated pilot inputs and configurable atmosphere, wind, turbulence, and gusts.
- 3D Animation or Unreal Engine visualization with a flight HUD and navigation map.
- Flight-parameter scopes, post-flight reports and plots, and Flight Log Analyzer integration.
- Guided submission preparation with selected flight recordings and an engineering report.

## Requirements

- MATLAB R2026b and Simulink
- Aerospace Blockset and Aerospace Toolbox
- UAV Toolbox and Simulink 3D Animation
- [Simulation 3D Joystick Calibrator](https://www.mathworks.com/matlabcentral/fileexchange/185031-simulation-3d-joystick-calibrator)
- MATLAB Support for OpenJDK, or a usable MATLAB Java runtime
- A compatible RC controller or joystick for manual flight

Project startup checks software dependencies and guides any required setup. See the [installation guide](Docs/UserGuide.md#dependencies).

Unreal Engine visualization also requires the matching **Windows runtime bundle**, which is separate from the source-only download. Keep `AutoVrtlEnv.exe`, `AutoVrtlEnv/`, and `Engine/` together under `Support/Visualization/UEVisualization/`. No Unreal Editor or compiler is required. See [visualization setup](Docs/UserGuide.md#flight-hud).

## Getting Started

1. Open `Virtual_Environment.prj` in MATLAB before running any workflow.
2. Use **1a. Data Setup: Excel template based import** or **1b. Data Setup: DATCOM import**. Enter your aircraft's data, save the file, and select **Run All**.
3. Open **2. Validate Aircraft Design**, select your class, enter its payload/loading data, save, and select **Run All**.
4. Open **3. Launch simulation model**. Configure and calibrate **Pilot Input**, select an **Environment**, and choose visualization and flight-parameter plots.
5. Run the simulation, review the flight report, and explicitly save the recordings you want to retain.

The main model is `Simulation/FlightSimualtion.slx`. Use your own aircraft-kit data; the files in `Example` illustrate data formats and calibration.

Use **Flight Analysis Report (optional)** to review saved runs, generate plots, or export data for UAV Toolbox's Flight Log Analyzer.

## Prepare Your Submission

Open **4. Prepare your submission**, enter team details, select East or West and your class, then choose the validated setup, two recorded flights, and engineering report.

- **Mission 01:** Sea Level Standard → `Submission/Flight Data/Mission01_SeaLevel.mat`
- **Mission 02:** Lakeland for East or Van Nuys for West → `Submission/Flight Data/Mission02_Competition.mat`
- **Engineering report:** one PDF in `Submission/Engineering Report/`, named `Competition_Class_TeamNumber_TeamName.pdf`—for example, `East_Micro_101_TeamAlpha.pdf`.

The app checks the selected assets and preserves their recorded identities. Review and export the final ZIP to `Submission/Packages/`; this is the artifact to submit.

For complete setup, flight, analysis, and submission instructions, see the [User Guide](Docs/UserGuide.md).

## License and Support

See [license.txt](license.txt). Send questions and bug reports to [roboticsarena@mathworks.com](mailto:roboticsarena@mathworks.com).

Copyright 2026 The MathWorks, Inc.
