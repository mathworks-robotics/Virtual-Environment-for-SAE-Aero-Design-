function aeroData = importDatcomAerodynamics(datcomFile,geometry,datcomMRC,elev,ail,rud)
%importDatcomAerodynamics - Map setup derivatives into DATCOM tables
%   aeroData = importDatcomAerodynamics(datcomFile,GEOMETRY,datcomMRC,ELEV,AIL,RUD)
%   uses the established geometry-limit sweeps and explicit effectiveness
%   inputs. The setup's historical aileron sweep precedence is preserved.
%
%   See also importDatcomData, extractAeroSummary

elev.Deltas=(geometry.ElevatorLimit(1):5:geometry.ElevatorLimit(2))';
ail.Deltas=(geometry.AileronLimit(1):5:geometry.AileronLimit(2))';
rud.Deltas=(geometry.RudderLimit(1):geometry.RudderLimit(2))';
aeroData=importDatcomData(datcomFile,geometry,datcomMRC, ...
    'CLde_perDeg',elev.CLde_perDeg,'Cmde_perDeg',elev.Cmde_perDeg, ...
    'CDde_perDeg',elev.CDde_perDeg,'ElevatorDeltas',elev.Deltas, ...
    'Clda_perDeg',ail.Clda_perDeg,'Cnda_perDeg',ail.Cnda_perDeg, ...
    'AileronDeltas',ail.Deltas,'CYdr_perDeg',rud.CYdr_perDeg, ...
    'Cndr_perDeg',rud.Cndr_perDeg,'Cldr_perDeg',rud.Cldr_perDeg, ...
    'RudderDeltas',rud.Deltas,'BetaSweep',rud.BetaSweep);
aeroData=extractAeroSummary(aeroData);
end
