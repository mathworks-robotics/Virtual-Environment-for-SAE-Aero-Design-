function clearance=indraVisualGroundClearance(roll,pitch,actorScale)
%INDRAVISUALGROUNDCLEARANCE Scaled Custom Aircraft visual clearance, metres.
% This is an artwork-origin correction, NOT aircraft CG or contact physics.
% Runway marking elevation is added separately by the visualization model.
% Optional uniform actor scale is additional to the mesh's authored 1.5 scale.
% Two-input callers retain the original unity actor-scale behavior.
if nargin<3, actorScale=1; end
validateattributes(roll,{'numeric'},{'scalar','real','finite'});
validateattributes(pitch,{'numeric'},{'scalar','real','finite'});
validateattributes(actorScale,{'numeric'},{'scalar','real','finite','positive'});
parts=customAircraftVisualParts;
lowest=inf;
% NED pitch becomes negative pitch in the MATLAB actor (X forward,Y left,Z up).
vertical=[sin(pitch),cos(pitch)*sin(roll),cos(pitch)*cos(roll)];
for k=1:numel(parts)
    vertices=double(parts(k).vertices)+double(parts(k).pivot);
    lowest=min(lowest,min(vertices*vertical.'));
end
clearance=-lowest*double(actorScale);
end
