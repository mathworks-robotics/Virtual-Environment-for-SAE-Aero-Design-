function heading=wrapFlightHeadingDegrees(heading)
%WRAPFLIGHTHEADINGDEGREES Display-only heading in [0,360) degrees.
% Zero and 360 describe the same direction; full turns are represented by 0.
% Do not use this display conversion to replace unwrapped turn measurements.
heading=mod(heading,360);
% A tiny negative input can round up to exactly 360 in floating point.
heading(heading>=360)=0;
end
