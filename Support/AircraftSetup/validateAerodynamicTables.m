function validateAerodynamicTables(aeroData, geometry)
%VALIDATEAERODYNAMICTABLES Check the main model's aerodynamic lookup inputs.
% Used when preparing new Excel/DATCOM setups, not when reading saved runs.
% Axes are degrees; rudder additionally supports [deflection x beta x alpha]. This checks
% numerical compatibility and, when geometry is supplied, control coverage.
% It does not certify aircraft realism or competition-rule compliance.
% No sorting, reshaping, interpolation, filling or workspace side effects.
arguments
    aeroData (1,1) struct
    geometry (1,1) struct = struct
end
for group=["elevatorData","aileronData","rudderData"]
    label="aeroData."+group;
    requireField(aeroData,group,"aeroData");
    data=aeroData.(group);
    if ~isstruct(data) || ~isscalar(data)
        error('AerodynamicTables:InvalidGroup','%s must be a scalar structure.',label);
    end
    sweep="Alpha";
    if group=="rudderData", sweep="Beta"; end
    requireField(data,"ControlDeflections",label);
    requireField(data,sweep,label);
    checkAxis(data.ControlDeflections,label+".ControlDeflections");
    checkAxis(data.(sweep),label+"."+sweep);
    expected=[numel(data.ControlDeflections),numel(data.(sweep))];
    multiAlpha=false;
    if group=="rudderData" && isfield(data,'Alpha') && numel(data.Alpha)>1
        checkAxis(data.Alpha,label+".Alpha");
        expected(3)=numel(data.Alpha);
        multiAlpha=true;
    elseif group=="rudderData" && isfield(data,'Alpha') && ...
            (~isnumeric(data.Alpha) || ~isreal(data.Alpha) || ~isscalar(data.Alpha) || ~isfinite(data.Alpha))
        error('AerodynamicTables:InvalidAxis','%s.Alpha must be a finite scalar or increasing vector.',label);
    end
    coefficients=["CL","CD","Cm","CY","Cl","Cn"];
    % The current Elevator Contribution uses only these three tables.
    if group=="elevatorData", coefficients=["CL","CD","Cm"]; end
    for coefficient=coefficients
        requireField(data,coefficient,label);
        values=data.(coefficient);
        if ~isnumeric(values) || ~isreal(values) || ...
                (~multiAlpha && ~ismatrix(values)) || ndims(values)>3 || ...
                any(~isfinite(values),'all')
            error('AerodynamicTables:InvalidTable', ...
                '%s.%s must be a finite, real numeric table. No samples were filled or repaired.', ...
                label,coefficient);
        end
        if ~isequal(size(values),expected)
            error('AerodynamicTables:TableSize', ...
                ['%s.%s has size %s; expected %s: rows match ControlDeflections, ' ...
                'columns match %s and rudder pages match Alpha when swept. Correct the source table before simulation.'], ...
                label,coefficient,mat2str(size(values)),mat2str(expected),sweep);
        end
    end
end
if ~isempty(fieldnames(geometry))
    for surface=["Elevator","Aileron","Rudder"]
        limitName=surface+"Limit";
        requireField(geometry,limitName,"geometry");
        limits=geometry.(limitName);
        if ~isnumeric(limits) || ~isreal(limits) || numel(limits)~=2 || ...
                any(~isfinite(limits)) || limits(1)>=limits(2)
            error('AerodynamicTables:InvalidControlLimit', ...
                'geometry.%s must contain finite increasing [min max] limits in degrees.',limitName);
        end
        axis=aeroData.(lower(surface)+"Data").ControlDeflections;
        if limits(1)<axis(1) || limits(2)>axis(end)
            error('AerodynamicTables:ControlCoverage', ...
                ['geometry.%s [%g, %g] deg exceeds the %s table range [%g, %g] deg. ' ...
                 'Reduce the control limits or supply aerodynamic data covering the full range; do not rely on extrapolation.'], ...
                limitName,limits(1),limits(2),surface,axis(1),axis(end));
        end
        if axis(1)>0 || axis(end)<0
            error('AerodynamicTables:NeutralCoverage', ...
                '%s table must bracket zero deflection for its neutral contribution.',surface);
        end
    end
end
end

function checkAxis(values,label)
if ~isnumeric(values) || ~isreal(values) || ~isvector(values) || ...
        numel(values)<2 || any(~isfinite(values),'all') || any(diff(values(:))<=0)
    error('AerodynamicTables:InvalidAxis', ...
        ['%s must contain at least two finite, real numeric breakpoints in strictly ' ...
        'increasing order. Check the minimum:step:maximum sweep; a single-point ' ...
        'axis cannot drive the model''s 2-D lookup tables.'],label);
end
end

function requireField(data,field,label)
if ~isfield(data,field)
    error('AerodynamicTables:MissingField', ...
        '%s.%s is required by the main model. Supply this field before simulation.',label,field);
end
end
