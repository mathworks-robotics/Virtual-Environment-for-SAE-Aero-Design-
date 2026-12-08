# Virtual Environment for SAE Aero Design

[![View on File Exchange](https://www.mathworks.com/matlabcentral/images/matlab-file-exchange.svg)](https://www.mathworks.com/matlabcentral/fileexchange/184242-virtual-environment-for-sae-aero-design)
[![Open in MATLAB Online](https://www.mathworks.com/images/responsive/global/open-in-matlab-online.svg)](https://matlab.mathworks.com/open/fileexchange/v1?id=184242)

## Overview

A MATLAB and Simulink environment for SAE Aero Design teams to model their aircraft, fly with an RC controller or joystick, analyze flight performance, and prepare challenge submissions.

The six-degree-of-freedom model combines aircraft geometry, mass, aerodynamics, propulsion, and environmental conditions. Teams can choose from eight environment presets or define custom conditions.

<img src="Images/SimulinkModel.png" alt="SAE Aero Design Simulink model" width="850"/>

## Key Features

- Aircraft-data setup using an Excel template or DIGITAL DATCOM.
- Design validation for Regular, Advanced, and Micro classes.
- Calibrated pilot inputs and configurable atmosphere, wind, turbulence, and gusts.
- 3D Animation or Unreal Engine visualization with a flight HUD and navigation map.
- Flight-parameter scopes, post-flight reports and plots, and Flight Log Analyzer integration.
- Guided submission preparation with selected flight recordings and an engineering report.

## What's New in V3.0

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

1. Open `Virtual_Environment.prj` in MATLAB R2026b before running any workflow.
2. Use **1a. Data Setup: Excel template based import** or **1b. Data Setup: DATCOM import**. Enter your aircraft's data, save the file, and select **Run All**.
3. Open **2. Validate Aircraft Design**, select your class, enter its payload/loading data, save, and select **Run All**.
4. Open **3. Launch simulation model**. Configure and calibrate **Pilot Input**, select an **Environment**, and choose visualization options and flight-parameter plots.
5. Run the simulation, review the flight report, and explicitly save the recordings you want to retain.

The main model is `Simulation/FlightSimualtion.slx`. Use your own aircraft-kit data; the files in `Example` illustrate data formats and calibration.

Use **Flight Analysis Report (optional)** to review saved runs, generate plots, or export data for UAV Toolbox's Flight Log Analyzer.

Follow [Overview.mlx](Overview.mlx) for the guided project workflow.

## Build with Agentic AI

See how you can extend this template using [MATLAB & Simulink Agentic Workflows](https://www.mathworks.com/products/agentic-ai.html). In a separate model copy, an AI agent replaces the throttle-to-thrust lookup table with a Simscape battery, ESC, motor, and propeller network, checks the model, and replays a mission in Unreal Engine.

- [**MATLAB Agentic Toolkit (MATK):**](https://www.mathworks.com/products/matlab-agentic-toolkit.html?s_tid=agentic_hub_ml_toolkit) runs MATLAB code and checks supporting calculations.
- [**Simulink Agentic Toolkit (SATK):**](https://www.mathworks.com/products/simulink-agentic-toolkit.html?s_tid=agentic_hub_sl_toolkit) inspects, edits, and checks model structure using tools such as `model_read`, `model_edit`, and `model_check`.
- **Model Context Protocol (MCP):** connects the AI agent to these tools in the MATLAB session, with the engineer defining scope and reviewing changes.

[<img src="Images/AgenticAIDemo.jpg" alt="Watch the agentic AI demo: replace lookup-table propulsion with Simscape and verify aircraft flight" width="850"/>](Video/Agentic_Propulsion_Simscape_Demo.mp4)

Click the preview to open the three-minute demo video.

## Requirements

- MATLAB R2026b and Simulink
- Aerospace Blockset and Aerospace Toolbox
- UAV Toolbox and Simulink 3D Animation
- [Simulation 3D Joystick Calibrator](https://www.mathworks.com/matlabcentral/fileexchange/185031-simulation-3d-joystick-calibrator)
- MATLAB Support for OpenJDK, or a usable MATLAB Java runtime
- A compatible RC controller or joystick for manual flight

Project startup checks software dependencies and guides any required setup.

## License and Support

See [license.txt](license.txt). Send questions and bug reports to [roboticsarena@mathworks.com](mailto:roboticsarena@mathworks.com).

Copyright 2026 The MathWorks, Inc.
