function packet = encodeFlightHudMap(header,positionUp,euler,velocityNED,originNED,rotation,start,headingOffset,layout)
%ENCODEFLIGHTHUDMAP Display-only v1 map message, 44 binary64 values.
% Applies the shared initial.Unreal transform without reinterpreting Z.
% Header is the first five elements of the matching core HUD packet.
arguments
    header (1,5) double
    positionUp (1,3) double
    euler (1,3) double
    velocityNED (1,3) double
    originNED (1,3) double {mustBeFinite}
    rotation (3,3) double {mustBeFinite}
    start (1,3) double {mustBeFinite}
    headingOffset (1,1) double {mustBeFinite}
    layout (1,1) struct
end
assert(numel(layout.RangeRadii_m)==5 && isequal(size(layout.RangeColours),[5 3]), ...
    'FlightHUD:MapLayoutVersion','Map protocol v1 requires five range rings.');
originUp=originNED.*[1 1 -1];
local=rotation*(positionUp-originUp)'+start';
values=[local(1:2)' mod(rad2deg(euler(3)+headingOffset),360) ...
    positionUp(3)-originUp(3) hypot(velocityNED(1),velocityNED(2))];
geometry=[layout.Runway.CenterXY_m layout.Runway.Size_m ...
    layout.DLZ.CenterXY_m layout.DLZ.Size_m layout.DLZ.Yaw_deg ...
    5 reshape(layout.RangeRadii_m,1,5) reshape(layout.RangeColours',1,15) ...
    layout.MownField.Center_m(1:2) layout.MownField.Size_m(1:2)];
assert(all(isfinite(geometry)),'FlightHUD:InvalidMapLayout','Nonfinite map geometry.');
valid=header(5)==1 && all(isfinite([positionUp euler velocityNED values]));
if ~valid, values(:)=NaN; end
packet=[header(1:4) double(valid) values geometry];
end
