function Initialization
% Model initialization runs in a function workspace; only owned initial
% conditions are published. Aircraft inputs and physical calculations are unchanged.
%% 
% =========================================================================
% Initialization.m
%
% CORE FILE — DO NOT MODIFY
% -------------------------------------------------------------------------
% This file sets the fixed initial conditions for the SAE Aero Design
% Simulation Challenge. All teams use identical initial conditions so
% that simulation results are directly comparable across entries.
%
% HOW THIS FILE IS CALLED:
%   This file is set as the InitFcn callback of FlightSimualtion.slx.
%   It runs automatically every time the Simulink model is opened or
%   executed, ensuring buses and initial conditions are always loaded.
%   You can also run it manually from the Command Window: >> Initialization
%
% WHAT THIS FILE SETS:
%   — Fixed start position, attitude, and velocity (same for all teams)
%   — Simulink bus object definitions (ACStatesBus, PilotInputsBus, etc.)
%   — NED frame initial position vector for the 6-DOF block
%
% WHAT THIS FILE DOES NOT SET:
%   — CG body position (set in geometry section of your setup file)
%   — Propulsion arm location (set in geometry section of your setup file)
%   — Input device selection/calibration (main model's Calibrated Fixed-Wing Input)
%
% If you believe there is a bug or need a change, contact your team
% advisor or the MathWorks Aerospace Education Team.
% =========================================================================
%
%
% ALTITUDE CONVENTION:
%   Altitude_MSL — height above mean sea level (WGS84 ellipsoid)
%                  Used by: ISA atmosphere block, 6-DOF NED frame (z = -Altitude_MSL)
%   Altitude_AGL — height above ground level at KVNY field
%                  Used by: mission logic, landing detection, obstacle clearance
%   Relationship during simulation:
%                  Altitude_AGL = Altitude_MSL_current - initial.Altitude_MSL
%                  At start: Altitude_AGL = 0 (aircraft on runway)
%
% FIXED START CONDITIONS (same for all teams):
%   Position  — runway threshold, KVNY
%   Heading   — 0 deg (North / +X in the simulation NED frame)
%   Pitch     — simulation.Contact.GroundPitch_rad (configured ground rest)
%   Roll/Yaw  — 0 (wings level, aligned with runway)
%   Velocity  — near-zero (u = 0.1 m/s to avoid singularity at startup)
%   Ang rates — 0 (stationary on ground)
%
% =========================================================================


%% Aircraft Orientation and Angular Rates
% Fixed runway start attitude. All angles in radians.

% Apply the explicitly prepared single-flight loading to model-workspace
% inputs before initialization. No aircraft data or model file is saved.
stageMissionConfiguration(bdroot);
[parameters,~,missing]=readAircraftSetup;
if ~isempty(missing), error('Initialization:MissingSetup','Run setup and class validation first.'); end
parameters=aircraftParameterSchema(parameters,"structured");
initial=parameters.initial;

initial.Heading  = 0;              % [rad] Runway direction: North / simulation +X
initial.Roll    = 0;                % [rad]  Wings level on runway
% Start at the same resting attitude used by the contact spring. A separate
% initial-pitch constant creates an artificial settling moment before flight.
initial.Pitch   = parameters.simulation.Contact.GroundPitch_rad;
initial.Yaw     = initial.Heading;  % [rad]  Aligned with runway heading at start

initial.p = 0;                      % [rad/s]  Roll rate  — stationary on ground
initial.q = 0;                      % [rad/s]  Pitch rate — stationary on ground
initial.r = 0;                      % [rad/s]  Yaw rate   — stationary on ground

% Initial velocity components in body frame [m/s]
% u = 0.1 m/s (near-zero) avoids a divide-by-zero singularity in the
% aerodynamic force computation at t = 0. This is not a launch velocity.
initial.u = 0.1;                    % [m/s]  Forward velocity (body x-axis)
initial.v = 0;                      % [m/s]  Lateral velocity (body y-axis)
initial.w = 0.001;                      % [m/s]  Vertical velocity (body z-axis, positive down)


%% Initial Position
% Position is selected by the Environment mask. Presets are read from the
% environment data dictionary; custom definitions use the mask fields.

environmentBlocks = find_system(bdroot, ...
    'SearchDepth', 1, ...
    'MatchFilter', @Simulink.match.allVariants, ...
    'BlockType', 'SubSystem', ...
    'MaskType', 'SAE Aero Environment');
if numel(environmentBlocks) ~= 1
    error('Initialization:EnvironmentBlock', ...
        'Expected one top-level SAE Aero Environment subsystem.');
end
activeEnvironment = EnvironmentMask.resolveForBlock(environmentBlocks{1});

initial.Latitude = activeEnvironment.Location.Latitude_deg;        % [deg]
initial.Longitude = activeEnvironment.Location.Longitude_deg;      % [deg]
initial.Altitude_MSL = activeEnvironment.Location.Elevation_MSL_m; % [m]
                                                    %       Used by ISA atmosphere and NED frame init
initial.Altitude_AGL =  0;                   % [m]    Height above ground at start (on runway)
                                             %        Used by mission logic and landing detection
                                             %        During simulation:
                                             %        Altitude_AGL = Altitude_MSL_current
                                             %                       - initial.Altitude_MSL

% Initial inertial position vector [x, y, z] in NED frame
% NED origin coincides with the runway threshold (start position).
% The Simulink flat-earth block uses initial.Latitude, initial.Longitude,
% and initial.Altitude_MSL directly — no separate origin_ variables needed.
% Aircraft starts at the NED origin — x=North, y=East, z=Down
initial.CGInertial.X = 0;                     % [m]  North from runway threshold
initial.CGInertial.Y = 0;                     % [m]  East  from runway threshold
initial.CGInertial.Z = -initial.Altitude_MSL; % [m]  Down  (negative = above MSL datum)

initial.Xe = [initial.CGInertial.X, ...
              initial.CGInertial.Y, ...
              initial.CGInertial.Z];      % [m]  Initial position vector for 6-DOF block

% Challenge-scene visual transform. ACStates.Xe reports altitude as positive
% up, while the Simulation 3D aircraft block consumes NED position with
% positive Z down. The visualization subsystem therefore reverses only the
% vertical coordinate, removes the local origin, places the rendered
% aircraft at the START centre, and aligns its initial heading with the
% scene runway. With the standard zero initial heading the horizontal
% rotation is identity; retain the transform contract for all consumers.
initial.Unreal.RunwayStart_m = [0, 0, 0];
initial.Unreal.HeadingOffset_rad = -initial.Heading;
unrealHeading = initial.Unreal.HeadingOffset_rad;
initial.Unreal.NEDToRunway = ...
    [cos(unrealHeading), -sin(unrealHeading), 0; ...
     sin(unrealHeading),  cos(unrealHeading), 0; ...
                      0,                   0, -1];

% The model stores aircraft data in its model workspace. Explicitly update
% that copy so the selected environment cannot be shadowed by a previously
% saved initial altitude.
modelWorkspace = get_param(bdroot, 'ModelWorkspace');
modelDirtyState = get_param(bdroot, 'Dirty');
modelWorkspace.assignin('initial', initial);
assignin('base','initial',initial);
set_param(bdroot, 'Dirty', modelDirtyState);
end
