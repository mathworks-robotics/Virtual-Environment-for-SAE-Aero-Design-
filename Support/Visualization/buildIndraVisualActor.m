function buildIndraVisualActor(parentActor,world)
%BUILDINDRAVISUALACTOR Create Indra_Falcons artwork, without physics.
% Internal actor identifiers retain compatibility with the packaged viewer.
% All named children are created before the Generic Actor input ports execute.
parts=customAircraftVisualParts;
parentActor.CoordinateSystem='MATLAB';
parentActor.Mobility=sim3d.utils.MobilityTypes.Movable;
parentActor.Physics=false;
parentActor.Collisions=false;
parentActor.Gravity=false;
for k=1:numel(parts)
    part=parts(k);
    actor=sim3d.Actor(ActorName=part.name,CoordinateSystem='MATLAB', ...
        Mobility=sim3d.utils.MobilityTypes.Movable);
    add(world,actor,parentActor);
    actor.Vertices=part.vertices;
    actor.Faces=part.faces-1;
    actor.Normals=part.normals;
    actor.Translation=part.pivot;
    actor.Color=part.color;
    actor.TwoSided=true;
    actor.Shadows=true;
    actor.Metallic=0.05;
    actor.Specular=0.25;
    actor.Physics=false;
    actor.Collisions=false;
    actor.Gravity=false;
end
% The shared Scene Configuration owns the camera and attaches it by actor
% name. Do not register/set a second viewpoint: an initialization-only view
% can remain at its start position when the Generic Actor moves.
end
