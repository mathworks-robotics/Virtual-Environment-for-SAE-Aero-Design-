% =========================================================================
% extractAeroSummary.m
%
% SUPPORT FILE — DO NOT MODIFY
% -------------------------------------------------------------------------
% This file is part of the SUPPORT/ layer of the simulation framework.
% It extracts scalar aerodynamic summary values from the imported lookup
% tables and stores them back into the aeroData struct.
%
% These scalars are used by validateDesign.m and analyzePerformance.m.
% They are always derived from the lookup tables — never entered manually —
% so they are guaranteed to stay in sync with the simulation data.
%
% If you believe there is a bug or need a change, contact your team
% advisor or the MathWorks Aerospace Education Team.
% =========================================================================
%
% EXTRACTED SCALARS (all at zero elevator deflection, beta = 0):
%
%   aeroData.CLmax          - Maximum lift coefficient                   [-]
%                             max(CL) at zero deflection, across all alpha
%
%   aeroData.stallCaptured  - logical: true if CLmax is in the interior of
%                             the alpha range (lift curve peaked within data)
%                             false if CLmax is at the last alpha point
%                             (data may not extend past stall)
%
%   aeroData.CD_atAlpha0    - Drag at alpha = 0, not necessarily zero lift
%   aeroData.CD_atZeroLift  - Drag at the unique bracketed pre-peak CL = 0
%   aeroData.CD0            - Alias for CD_atZeroLift in newly prepared data
%
%   aeroData.CLalpha_perDeg - Lift curve slope                      [1/deg]
%                             local secant around alpha = 0; not a stall-wide mean
%   aeroData.Summary       - Evaluation interval, method and availability
%
% INTERPOLATION POLICY:
%   Zero deflection — exact match used if present, otherwise linear
%   interpolation between the two nearest deflection values.
%   Alpha = 0 — exact match used if present, otherwise linear
%   interpolation between the two nearest alpha values.
%
% =========================================================================

function aeroData = extractAeroSummary(aeroData)
% EXTRACTAEROSUMMARY  Derive scalar aero coefficients from imported tables
%
% SYNTAX:
%   aeroData = extractAeroSummary(aeroData)
%
% INPUT / OUTPUT:
%   aeroData - struct from setup file, with fields:
%                .elevatorData  (from importAeroData)
%                .rudderData
%                .aileronData
%              On return, summary and interpolation-limit fields are added:
%                .CLmax          [-]
%                .CD_atAlpha0, .CD_atZeroLift, .CD0 [-]
%                .CLalpha_perDeg [1/deg]
%                .validAlphaRange_deg [1x2 deg]
%                .validBetaRange_deg  [1x2 deg]

    % ---- Extract elevator table components ------------------------------
    deflections = aeroData.elevatorData.ControlDeflections;  % [nDefl x 1]
    alphaVec    = aeroData.elevatorData.Alpha;                % [nAlpha x 1]
    betaVec     = aeroData.rudderData.Beta;                   % [nBeta x 1]

    % Saturation limits used by the aerodynamic protection blocks.
    aeroData.validAlphaRange_deg = [min(alphaVec(:)), max(alphaVec(:))];
    aeroData.validBetaRange_deg  = [min(betaVec(:)), max(betaVec(:))];

    % Both import paths (importAeroData and importDatcomData) produce clean
    % 2D arrays [nDefl x nAlpha] — no third beta dimension.
    CL_2D = aeroData.elevatorData.CL;   % [nDefl x nAlpha]
    CD_2D = aeroData.elevatorData.CD;   % [nDefl x nAlpha]

    % ---- Step 1: get rows at zero elevator deflection -------------------
    CL_zeroDefl = interpolateAtZero(deflections, CL_2D);   % [1 x nAlpha]
    CD_zeroDefl = interpolateAtZero(deflections, CD_2D);   % [1 x nAlpha]

    % ---- CLmax and stall-capture check ---------------------------------
    % Maximum CL across the entire alpha sweep at zero deflection
    [aeroData.CLmax, CLmaxIdx] = max(CL_zeroDefl);

    % stallCaptured = true  if CLmax is in the interior of the alpha range
    % A boundary maximum is not evidence of an interior sampled lift peak.
    aeroData.stallCaptured = (CLmaxIdx > 1 && CLmaxIdx < length(alphaVec));
    if ~aeroData.stallCaptured
        fprintf(['extractAeroSummary: CLmax is at a sampled boundary ' ...
            '(%.1f deg); an interior lift peak is not captured.\n'],alphaVec(CLmaxIdx));
    end

    % Keep alpha-zero drag distinct from drag at the zero-lift angle.
    aeroData.CD_atAlpha0 = interpolateAtAlphaZero(alphaVec, CD_zeroDefl);
    aeroData.CL_atAlpha0 = interpolateAtAlphaZero(alphaVec, CL_zeroDefl);
    [aeroData.CD_atZeroLift,zeroLiftAlpha,status] = zeroLiftDrag( ...
        alphaVec,CL_zeroDefl,CD_zeroDefl,CLmaxIdx);
    aeroData.CD0 = aeroData.CD_atZeroLift;

    % ---- CLalpha [1/deg] ------------------------------------------------
    % Use the closest samples bracketing zero. A boundary zero uses its
    % adjacent interval, recorded explicitly as a one-sided estimate.
    lo=find(alphaVec<0,1,'last'); hi=find(alphaVec>0,1,'first');
    method="Local secant bracketing alpha = 0";
    if isempty(lo), lo=find(alphaVec==0,1); method="One-sided local secant at alpha = 0"; end
    if isempty(hi), hi=find(alphaVec==0,1); method="One-sided local secant at alpha = 0"; end
    if isempty(lo) || isempty(hi) || lo==hi
        error('extractAeroSummary:noLocalSlope','Need two samples adjacent to or bracketing alpha = 0.');
    end
    aeroData.CLalpha_perDeg = (CL_zeroDefl(hi)-CL_zeroDefl(lo))/(alphaVec(hi)-alphaVec(lo));
    aeroData.Summary.SchemaVersion=2;
    aeroData.Summary.NeutralDeflection_deg=0;
    aeroData.Summary.SlopeReferenceAlpha_deg=0;
    aeroData.Summary.SlopeInterval_deg=[alphaVec(lo),alphaVec(hi)];
    aeroData.Summary.SlopeMethod=method;
    aeroData.Summary.ZeroLiftAlpha_deg=zeroLiftAlpha;
    aeroData.Summary.ZeroLiftStatus=status;

    fprintf(['extractAeroSummary: ' ...
             'CLmax = %.3f | CD(alpha=0) = %.4f | CD(CL=0) = %.4f | local CLalpha = %.4f /deg\n'], ...
        aeroData.CLmax,aeroData.CD_atAlpha0,aeroData.CD_atZeroLift,aeroData.CLalpha_perDeg);
    if status~="Available", fprintf('extractAeroSummary: zero-lift drag unavailable: %s.\n',status); end
end

function [drag,angle,status]=zeroLiftDrag(alpha,lift,cd,peak)
% Use a unique root on the sampled pre-peak branch; never extrapolate.
alpha=alpha(:); lift=lift(:); cd=cd(:);
alpha=alpha(1:peak); lift=lift(1:peak); cd=cd(1:peak);
exact=find(lift==0);
crossings=find(lift(1:end-1).*lift(2:end)<0);
angles=alpha(exact); drags=cd(exact);
for crossingIndex=1:numel(crossings)
    k=crossings(crossingIndex);
    weight=-lift(k)/(lift(k+1)-lift(k));
    angles(end+1,1)=alpha(k)+weight*(alpha(k+1)-alpha(k)); %#ok<AGROW>
    drags(end+1,1)=cd(k)+weight*(cd(k+1)-cd(k)); %#ok<AGROW>
end
drag=NaN; angle=NaN; status="No zero-lift crossing in sampled pre-peak data";
if isscalar(angles)
    drag=drags(1); angle=angles(1); status="Available";
elseif numel(angles)>1
    status="Ambiguous zero-lift crossings in sampled pre-peak data";
end
end


% =========================================================================
function rowAtZero = interpolateAtZero(deflections, data2D)
% Extract or interpolate a [1 x nAlpha] row at elevator deflection = 0.
%
% INPUTS:
%   deflections - [nDefl x 1] sorted deflection breakpoints [deg]
%   data2D      - [nDefl x nAlpha] coefficient table
%
% OUTPUT:
%   rowAtZero   - [1 x nAlpha] values at zero deflection

    exactIdx = find(deflections == 0, 1);
    if ~isempty(exactIdx)
        rowAtZero = data2D(exactIdx, :);
        return;
    end

    % Linear interpolation between bracketing deflections
    lowerIdx = find(deflections < 0, 1, 'last');
    upperIdx = find(deflections > 0, 1, 'first');

    if isempty(lowerIdx) || isempty(upperIdx)
        error('extractAeroSummary:noZeroBracket', ...
            ['Cannot interpolate to zero deflection — table deflections are [%s].\n' ...
             'Add a zero-deflection row to your Excel template.'], ...
            num2str(deflections', '%.1f '));
    end

    d_lo = deflections(lowerIdx);
    d_hi = deflections(upperIdx);
    w    = (0 - d_lo) / (d_hi - d_lo);
    rowAtZero = (1 - w) * data2D(lowerIdx, :) + w * data2D(upperIdx, :);

    fprintf(['extractAeroSummary: zero deflection not in table — ' ...
             'interpolated from %.1f and %.1f deg\n'], d_lo, d_hi);
end


% =========================================================================
function valueAtZero = interpolateAtAlphaZero(alphaVec, rowData)
% Extract or interpolate a scalar value at alpha = 0 from a [1 x nAlpha] row.
%
% INPUTS:
%   alphaVec - [nAlpha x 1] sorted alpha breakpoints [deg]
%   rowData  - [1 x nAlpha] coefficient values (already at zero deflection)
%
% OUTPUT:
%   valueAtZero - scalar value at alpha = 0

    exactIdx = find(alphaVec == 0, 1);
    if ~isempty(exactIdx)
        valueAtZero = rowData(exactIdx);
        return;
    end

    % Linear interpolation between bracketing alpha values
    lowerIdx = find(alphaVec < 0, 1, 'last');
    upperIdx = find(alphaVec > 0, 1, 'first');

    if isempty(lowerIdx) || isempty(upperIdx)
        error('extractAeroSummary:noAlphaZeroBracket', ...
            ['Cannot evaluate the alpha-zero summary — alpha values are [%s].\n' ...
             'Add an alpha = 0 row to your Excel template.'], ...
            num2str(alphaVec', '%.1f '));
    end

    a_lo = alphaVec(lowerIdx);
    a_hi = alphaVec(upperIdx);
    w    = (0 - a_lo) / (a_hi - a_lo);
    valueAtZero = (1 - w) * rowData(lowerIdx) + w * rowData(upperIdx);

    fprintf(['extractAeroSummary: alpha = 0 not in table — ' ...
             'Summary interpolated from alpha = %.1f and %.1f deg\n'], a_lo, a_hi);
end
