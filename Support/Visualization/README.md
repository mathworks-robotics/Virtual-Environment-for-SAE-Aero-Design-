# Aircraft visualization

`Scene/` contains the shared layout, scene initialization and metadata dependency
helpers. `UEVisualization/` in this supporting folder contains only the packaged Unreal
launcher and its required `AutoVrtlEnv/` and `Engine/` companion folders.
This is runtime infrastructure, not team-editable aircraft/environment input
data. Keep the complete bundle intact; folder placement is not access control.

Select **Unreal Engine** in the main model's Visualizations mask. The fixed
appearance is **Indra_Falcons**; Sky Hogg is retired. The separate MATLAB
Airfield Map is also retired; the Unreal HUD map and flight scopes remain.
Legacy internal actor identifiers (`CustomAircraft`) and helper filenames are
retained for runtime compatibility, not as another selectable aircraft.

<img src="../../Images/Aircraft.png" alt="Indra_Falcons aircraft visualization" width="650"/>

This selection changes artwork, visual clearance and chase-camera distance only.
It does not load CAD-team aircraft parameters or change team dynamics, mass, CG,
aerodynamics, propulsion, logging, validation or scores. The fixed mesh is not
scaled to team geometry. CAD parameterization is not part of this release.

`customAircraftVisualParts` applies a uniform **1.5** scale to the original
vertices and hinge pivots, once. Normals, winding and coordinate axes are unchanged.
Additional uniform actor scale is owned by the model-local
`aircraftVisualData.CustomAircraft.Scale` (currently 2, preserving the saved
appearance). Both the Scale input and visual-clearance calculation use it;
world position and simulated altitude are not multiplied. Clearance uses that
same scaled assembly, so its lowest point at the initial attitude rests on the
runway marking height. The original two-input clearance function retains unity
actor scale for compatibility. Chase offset remains
to `[-3 0 1.05] m`; its viewing direction is unchanged.

The retained pose-packing library block supplies 11-by-3 translation and rotation matrices.
Translation is scene X/Y/Z-up. Body rotation retains NED roll/pitch/yaw radians;
relative rows are body, propeller, rudder, elevator, left/right aileron, then
unused Sky Hogg parts. The Custom Aircraft adapter changes translation to X/-Y/Z and
rotation to roll/-pitch/-yaw for MATLAB-coordinate actors. Relative surface
Y/Z signs change once; no second degrees-to-radians conversion is applied.
Surfaces follow `ACStates.ControlCommands`
(pre-actuator degrees converted upstream); propeller angle is the existing
integrated visual spin, not measured RPM.

`assets/IndraVisualMesh.mat` contains only six fixed mesh parts, with provenance.
It is derived from the supplied INDRA team's assembled lightweight cache.
The original mesh and legacy helper filenames retain their provenance; the
display/branch is named Indra_Falcons; runtime actors retain CustomAircraft IDs.
`buildIndraVisualActor` and `indraVisualGroundClearance` remain stable model
entry points and both consume `customAircraftVisualParts`.
Source CAD, build parameters and standalone demonstration models remain local.
Vertices/normals/pivots use metres, X forward, Y left, Z up. Faces are stored
one-based and converted to zero-based indices only when creating actors.
All actors are passive: physics, collision and gravity are disabled.

`indraVisualGroundClearance` derives the artwork-origin height from the fixed
assembly at initial roll/pitch, including an optional uniform actor scale.
The existing runway marking height is added
separately. This does not change the model's ground-contact or CG definitions.
All child actors are built by the root actor's setup callback before their
rotation input ports run, avoiding stale/missing propeller actor references.
The shared Scene Configuration attaches its camera to the selected actor by
name. Its cached actor list is updated through the stock block callback.
No initialization-only custom viewpoint is substituted for the moving camera.
The Windows release now includes the packaged flight HUD viewer; see the
[runtime requirements](../../README.md#requirements) for the required bundle layout.
No Unreal Editor or compiler is required to use the prebuilt scene. Interactive
camera-key behavior requires a desktop viewer check; R2025b compatibility of
this new branch has not been established.

## Environment-fed HUD

The Unreal HUD receives `WindSpeed_mps` and `EnvironmentNameBytes` through the
Environment Bus. The two-row flight panel replaces only the displayed airspeed
with modeled wind magnitude; airspeed physics/logging remain unchanged. Active
environment name and simulation status are shown in the flight panel, alongside
the existing start/DLZ distances. The map shows a downwind arrow from the total
Environment body wind, transformed with the existing aircraft DCM. Bearing and
the map's telemetry footer have been removed. See
[FlightHudEnvironmentPacketEncoder.m](FlightHudEnvironmentPacketEncoder.m) for environment packet encoding
and [flightHudRuntimeManifest.json](flightHudRuntimeManifest.json) for the matching runtime version and layout.
