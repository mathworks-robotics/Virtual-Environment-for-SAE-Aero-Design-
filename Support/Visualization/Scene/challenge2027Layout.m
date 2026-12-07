function layout = challenge2027Layout
%CHALLENGE2027LAYOUT Shared metric geometry for the common visual scene.
% Used by the scene builder and runtime metadata. This is not a rule checker,
% ground-contact model or class selector. All SAE classes use this same scene.
% The DLZ size follows SAE 2027 section 8.6; its location is a project choice.

layout.SchemaVersion = 1;
layout.CoordinateSystem = "Local Cartesian Z-up; runway along +X";
layout.WorldOrigin_m = [0 0 0];
layout.RangeRadii_m = [200 500 1000 1500 2000];
layout.RangeColours = [1.00 0.78 0.00;0.00 0.68 0.72;0.05 0.45 0.90; ...
    0.88 0.30 0.65;1.00 0.35 0.02];
layout.Runway = struct('CenterXY_m',[93 0], 'Size_m',[200 12], ...
    'BoundsXY_m',[-7 193; -6 6]);
layout.MownField = struct('Size_m',[820 620 0.025], ...
    'Center_m',[63 0 0.003]);

pad = struct('Name',"Designated Landing Zone", 'RuleClass',"Advanced", ...
    'VisibleForAllClasses',true, 'CenterXY_m',[450 300], ...
    'Size_m',[8 8]*0.3048, 'Thickness_m',0.004, 'Yaw_deg',0, ...
    'SheetCount',2, 'SheetSize_m',[4 8]*0.3048, ...
    'VisualizationOnly',true);
pad.GroundElevation_m = layout.MownField.Center_m(3) + layout.MownField.Size_m(3)/2;
pad.SurfaceElevation_m = pad.GroundElevation_m + pad.Thickness_m;
pad.BoundsXY_m = [pad.CenterXY_m'-pad.Size_m'/2, pad.CenterXY_m'+pad.Size_m'/2];
pad.SheetCentersLocal_m = [-pad.Size_m(1)/4 0 pad.Thickness_m/2; ...
    pad.Size_m(1)/4 0 pad.Thickness_m/2];
[stakeX,stakeY] = ndgrid([-1 0 1]*pad.Size_m(1)/2,[-1 0 1]*pad.Size_m(2)/2);
pad.StakeCentersLocal_m = [stakeX(:),stakeY(:),repmat(pad.Thickness_m,9,1)];
layout.DLZ = pad;
end
