function name=legacyFlightSignalName(name)
%LEGACYFLIGHTSIGNALNAME Alias on a working copy; original names stay in records.
name=string(name);
contract=flightSignalContract().Signals;
for k=1:height(contract)
    current=contract.Bus(k)+"."+contract.Name(k);
    legacy=contract.Bus(k)+"."+contract.LegacyName(k);
    exact=name==current;
    component=startsWith(name,current+"(");
    name(exact)=legacy;
    name(component)=replace(name(component),current,legacy);
end
end
