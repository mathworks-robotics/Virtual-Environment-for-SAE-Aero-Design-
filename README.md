# Virtual Environment for SAE Aero Design

[![View on File Exchange](https://www.mathworks.com/matlabcentral/images/matlab-file-exchange.svg)](https://www.mathworks.com/matlabcentral/fileexchange/184242-virtual-environment-for-sae-aero-design)
[![Open in MATLAB Online](https://www.mathworks.com/images/responsive/global/open-in-matlab-online.svg)](https://matlab.mathworks.com/open/fileexchange/v1?id=184242)

## Overview

A MATLAB and Simulink environment for SAE Aero Design teams to model their aircraft, fly with an RC controller or joystick, analyze flight performance, and prepare challenge submissions.

The six-degree-of-freedom model combines aircraft geometry, mass, aerodynamics, propulsion, and environmental conditions. Teams can choose from eight environment presets or define custom conditions.

<img src="Images/SimulinkModel.png" alt="SAE Aero Design Simulink model" width="850"/>



**Acknowledgements**: MathWorks would like to thank Team Assailing Falcons,
Vellore Institute of Technology, Vellore, India for providing the aircraft 
data for this repository.

## Key Features

- Aircraft-data setup using an Excel template or DIGITAL DATCOM.
- Design validation for Regular, Advanced, and Micro classes.
- Calibrated pilot inputs and configurable atmosphere, wind, turbulence, and gusts.
- 3D Animation or Unreal Engine visualization with a flight HUD and navigation map.
- Flight-parameter scopes, post-flight reports and plots, and Flight Log Analyzer integration.
- Guided submission preparation with selected flight recordings and an engineering report.

## What's New in Version 3.0.0

- MATLAB R2026b workflow with startup dependency checks.
- App-based pilot input device calibration using the [Simulation 3D Joystick Calibrator](https://www.mathworks.com/matlabcentral/fileexchange/185031-simulation-3d-joystick-calibrator).
- Custom environment definitions for site location, atmospheric conditions, wind, turbulence, and gusts.
- Packaged Unreal Engine viewer with a student RC aircraft, live flight HUD, and navigation map.
- Class-specific design validation, post-flight scoring and reports, and Flight Log Analyzer integration.
- Guided submission workflow with automated packaging, explicit mission-file selection, and file-integrity checks.

## Participating in MathWorks SAE Aero Design Simulation Challenge 2027

The MathWorks SAE Aero Design Simulation Challenge 2027 is a virtual flight simulation challenge for teams participating in SAE Aero Design 2027.

This repository provides the MATLAB® and Simulink® template model that teams must use to participate in the challenge. To learn about the challenge rules, scoring criteria, and how to get started with the simulation model, watch the recorded launch webinar below.

[<img src="Images/Challenge Webinar.jpg" alt="Watch the Launch Webinar for MathWorks SAE Aero Design Simulation Challenge" width="850"/>](https://www.mathworks.com/videos/mathworks-sae-aero-design-simulation-challenge-1794830644069.html)

Click the preview to watch the recorded launch webinar.

## Getting Started

On Windows, opening the project downloads and verifies the matching Unreal
runtime from the shared folder when it is missing. Retry a failed download with
`checkFlightHudRuntime(Mode="install")`. For offline setup, extract
`Virtual_Environment_Unreal_Windows_2026b-20261211-render-presets-v1_Layout3.zip`
into the project root. Keep `Support/Visualization/UEVisualization/AutoVrtlEnv.exe`,
`AutoVrtlEnv`, and `Engine` together. The runtime is distributed separately from
Git history. 3D Animation and Off remain available without it.

1. Open `Virtual_Environment.prj` in MATLAB R2026b before running any workflow.
2. Use **1a. Data Setup: Excel template based import** or **1b. Data Setup: DATCOM import**. Enter your aircraft's data, save the file, and select **Run All**.
3. Open **2. Validate Aircraft Design**, select your class, enter its payload/loading data, save, and select **Run All**.
4. Open **3. Launch simulation model**. Configure and calibrate **Pilot Input**, select an **Environment**, and choose visualization options and flight-parameter plots.
5. Run the simulation, review the flight report, and explicitly save the recordings you want to retain.

For 2027 submissions, an unsaved model edit at flight start is recorded for offline review.
The app checks each recording's mission environment and validated aircraft setup.
You can change the environment preset and save the model between the two flights.

The main model is `Simulation/FlightSimualtion.slx`. Use your own aircraft-kit data; the files in `Example` illustrate data formats and calibration.

Use **Flight Analysis Report (optional)** to review saved runs, generate plots, or export data for UAV Toolbox's Flight Log Analyzer.

Follow [Overview.mlx](Overview.mlx) for the guided project workflow.

### Visualization performance

Open **Visualizations**, select **Unreal Engine**, and choose a **Render quality**
before starting the next flight:

| Preset | 3D render scale | Rendering target |
| --- | --- | --- |
| Lightweight | 75% | 30 FPS |
| Balanced | 100% | 50 FPS |
| High | 100% | 50 FPS |

Resize or maximize the Unreal window to set its display resolution. You can
independently select 3D render scale (50%, 75%, or 100%) and rendering rate
(15, 20, 25, 30, or 50 FPS, or **Every update**). Choose **Preset** in those
controls to follow the selected quality preset.
Start with Lightweight on an integrated GPU. Lowering 3D render scale preserves
full-resolution HUD text and the navigation map. These are rendering targets,
not guaranteed frame rates; performance depends on the laptop. A larger window
uses more GPU resources, so lower the 3D render scale if needed.

Physics, controller and scene updates stay at 50 Hz. The matching rendering
runtime skips drawing between frames without slowing those updates. Settings
apply on the next run and are kept within the project. Flight-parameter plots
can also be switched off without disabling recorded flight data.

## Build with Agentic AI

See how you can extend this template using [MATLAB & Simulink Agentic Workflows](https://www.mathworks.com/products/agentic-ai.html). In a separate model copy, an AI agent replaces the throttle-to-thrust lookup table with a Simscape battery, ESC, motor, and propeller network, checks the model, and replays a mission in Unreal Engine.

- **Model Context Protocol (MCP):** connects the AI agent to these tools in the MATLAB session, with the engineer defining scope and reviewing changes.
- [**MATLAB Agentic Toolkit (MATK):**](https://www.mathworks.com/products/matlab-agentic-toolkit.html?s_tid=agentic_hub_ml_toolkit) runs MATLAB code and checks supporting calculations.
- [**Simulink Agentic Toolkit (SATK):**](https://www.mathworks.com/products/simulink-agentic-toolkit.html?s_tid=agentic_hub_sl_toolkit) inspects, edits, and checks model structure using tools such as `model_read`, `model_edit`, and `model_check`.

[<img src="Images/AgenticAIDemo.jpg" alt="Watch the agentic AI demo: replace lookup-table propulsion with Simscape and verify aircraft flight" width="850"/>](Images/AgenticAIDemo.gif)

Click the thumbnail to watch the three-minute demo (no sound).

## Requirements

- MATLAB R2026b and Simulink
- Aerospace Blockset and Aerospace Toolbox
- UAV Toolbox and Simulink 3D Animation
- [Simulation 3D Joystick Calibrator](https://www.mathworks.com/matlabcentral/fileexchange/185031-simulation-3d-joystick-calibrator)
- MATLAB Support for OpenJDK, or a usable MATLAB Java runtime
- A compatible RC controller or joystick for manual flight

Project startup installs Simulation 3D Joystick Calibrator **v1.1.1** and, on
Windows, missing MATLAB Support for OpenJDK automatically. Accept the Windows
permission prompt if shown. The calibrator stays pinned to v1.1.1 when newer
versions appear. A different installed version is backed up before switching;
editable packages or libraries in use require attention. Existing Java is reused. Missing
licensed products or unsuccessful setup open MATLAB Add-Ons for completion.
Retry with `checkProjectDependencies(Mode="install")`; batch startup checks only.

The Command Window shows each dependency's version and whether it is ready,
newly installed, or needs action. If setup fails, follow the displayed action
and retry command. For full diagnostics without retrying installation, use
`checkProjectDependencies(Mode="details")` or `checkFlightHudRuntime(Mode="details")`.

## License and Support

See [license.txt](license.txt). Send questions and bug reports to [roboticsarena@mathworks.com](mailto:roboticsarena@mathworks.com).

Copyright 2026 The MathWorks, Inc.
