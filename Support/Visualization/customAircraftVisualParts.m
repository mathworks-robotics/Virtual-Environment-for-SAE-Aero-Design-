function parts=customAircraftVisualParts
%CUSTOMAIRCRAFTVISUALPARTS Fixed Indra_Falcons artwork, uniformly 1.5x.
% Scale local mesh vertices AND hinge pivots about the original assembly
% origin. Keep normals, axes and face winding unchanged. Additional uniform
% actor scale belongs to model-local aircraftVisualData and the clearance
% helper; neither the runway position nor world altitude is scaled.
cache=load(fullfile(fileparts(mfilename('fullpath')), ...
    'Assets','IndraVisualMesh.mat'),'parts');
parts=cache.parts;
visualScale=1.5;
for k=1:numel(parts)
    parts(k).vertices=visualScale*parts(k).vertices;
    parts(k).pivot=visualScale*parts(k).pivot;
    parts(k).name=strrep(parts(k).name,'INDRA','CustomAircraft');
end
end
