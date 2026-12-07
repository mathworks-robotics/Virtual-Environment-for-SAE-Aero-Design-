function checkAircraftLoading(aircraft)
%CHECKAIRCRAFTLOADING Competition-independent numerical mass-property checks.
% CG uses the setup datum; inertia is about the CG of this complete loading.
arguments
    aircraft (1,1) struct
end
g = aircraft.geometry;
i = aircraft.initial;
for field = ["Empty","Payload","GrossTO"]
    validateattributes(i.Mass.(field),{'numeric'},{'real','finite','scalar','nonnegative'});
end
if i.Mass.Empty<=0 || i.Mass.GrossTO<=0 || ...
        abs(i.Mass.GrossTO-i.Mass.Empty-i.Mass.Payload)>1e-6
    error('MissionLoading:InvalidMass','Flight mass must equal positive empty mass plus nonnegative payload mass (kg).');
end
for field = ["Span","Area","MAC","Length"]
    validateattributes(g.(field),{'numeric'},{'real','finite','scalar','positive'});
end
for axis = ["X","Y","Z"]
    validateattributes(g.CGBody.(axis),{'numeric'},{'real','finite','scalar'});
    validateattributes(g.Prop.(axis),{'numeric'},{'real','finite','scalar'});
end
validateattributes(g.CG_percentMAC,{'numeric'},{'real','finite','scalar'});
inertia = i.Inertia;
if ~isnumeric(inertia) || ~isreal(inertia) || ~isequal(size(inertia),[3 3]) || any(~isfinite(inertia),'all')
    error('MissionLoading:InvalidInertia','Enter a finite real 3-by-3 inertia tensor in kg*m^2 about this flight''s CG.');
end
tolerance = 1e-10*max(norm(inertia,'fro'),eps);
principal = eig((inertia+inertia')/2);
if norm(inertia-inertia','fro')>tolerance || any(principal<=0) || ...
        2*max(principal)>sum(principal)+tolerance
    error('MissionLoading:InvalidInertia','Inertia must be symmetric, positive definite and satisfy the principal-moment triangle inequality.');
end
end
