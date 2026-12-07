classdef ProjectDependenciesTest < matlab.unittest.TestCase
    % Offline inventory/service contracts; never installs/uninstalls software.
    methods (Test)
        function completeInventoryNeedsNoInstaller(testCase)
            [services,state]=fixture;
            report=WorkflowSupportInternal.ProjectDependencies.run("install",services);
            testCase.verifyTrue(report.Ready);
            testCase.verifyEqual(state('Installs'),0);
            testCase.verifyEqual(state('Windows'),0);
        end
        function authoringSupportIsOptional(testCase)
            inventory=completeInventory;
            report=WorkflowSupportInternal.ProjectDependencies.inspect(inventory);
            testCase.verifyTrue(report.Ready);
            testCase.verifyFalse(report.Items.Required(end));
            testCase.verifyEqual(report.Items.Status(end),"Missing");
        end
        function missingProductOpensOnlyAddOns(testCase)
            [services,state]=fixture;
            inventory=state('Inventory');
            inventory.Products(inventory.Products=="UAV Toolbox")=[];
            state('Inventory')=inventory;
            report=WorkflowSupportInternal.ProjectDependencies.run("install",services);
            testCase.verifyFalse(report.Ready);
            testCase.verifyEqual(state('Installs'),0);
            testCase.verifyEqual(state('Identifiers'),"UV");
        end
        function missingCalibratorRechecksAfterInstallation(testCase)
            [services,state]=fixture;
            state('Inventory')=missingCalibrator;
            report=WorkflowSupportInternal.ProjectDependencies.run("install",services);
            testCase.verifyTrue(report.Ready);
            testCase.verifyEqual(state('Installs'),1);
            testCase.verifyEqual(state('Windows'),0);
        end
        function disabledCalibratorIsNotReinstalled(testCase)
            [services,state]=fixture;
            inventory=state('Inventory'); inventory.Addons.Enabled(:)=false;
            state('Inventory')=inventory;
            report=WorkflowSupportInternal.ProjectDependencies.run("install",services);
            testCase.verifyEqual(report.Items.Status(7),"Disabled");
            testCase.verifyEqual(state('Installs'),0);
            testCase.verifyEqual(state('Windows'),1);
        end
        function unresolvedLibraryIsNotReinstalled(testCase)
            [services,state]=fixture;
            inventory=state('Inventory'); inventory.JoystickLibrary="";
            state('Inventory')=inventory;
            report=WorkflowSupportInternal.ProjectDependencies.run("install",services);
            testCase.verifyEqual(report.Items.Status(7),"Unresolved");
            testCase.verifyEqual(state('Installs'),0);
        end
        function unknownInventoryDoesNotInstallBlindly(testCase)
            [services,state]=fixture;
            inventory=missingCalibrator; inventory.AddonsKnown=false;
            state('Inventory')=inventory;
            report=WorkflowSupportInternal.ProjectDependencies.run("install",services);
            testCase.verifyEqual(report.Items.Status(7),"Unknown");
            testCase.verifyEqual(state('Installs'),0);
        end
        function unregisteredLibraryRequiresReview(testCase)
            [services,state]=fixture;
            inventory=missingCalibrator; inventory.JoystickLibrary="unregistered/library.slx";
            state('Inventory')=inventory;
            report=WorkflowSupportInternal.ProjectDependencies.run("install",services);
            testCase.verifyEqual(report.Items.Status(7),"Unverified");
            testCase.verifyEqual(state('Installs'),0);
        end
        function offlineFailureIsReportedWithoutFalseSuccess(testCase)
            [services,state]=fixture;
            state('Inventory')=missingCalibrator; state('FailInstall')=true;
            report=WorkflowSupportInternal.ProjectDependencies.run("install",services);
            testCase.verifyFalse(report.Ready);
            testCase.verifyTrue(any(contains(report.Messages,"Offline fixture")));
            testCase.verifyEqual(state('Windows'),1);
        end
        function unavailableUIHasTextFallback(testCase)
            [services,state]=fixture;
            state('Inventory')=missingCalibrator; state('FailInstall')=true;
            state('FailUI')=true; %#ok<NASGU> Handle map is observed by service closures.
            report=WorkflowSupportInternal.ProjectDependencies.run("install",services);
            testCase.verifyFalse(report.Ready);
            testCase.verifyTrue(any(contains(report.Messages,"Home > Add-Ons")));
            testCase.verifyTrue(any(contains(report.Messages,"No UI fixture")));
        end
        function checkOnlyNeverInvokesInstallOrUI(testCase)
            [services,state]=fixture;
            state('Inventory')=missingCalibrator;
            report=WorkflowSupportInternal.ProjectDependencies.run("check",services);
            testCase.verifyFalse(report.Ready);
            testCase.verifyEqual(state('Installs'),0);
            testCase.verifyEqual(state('Windows'),0);
        end
        function repeatAfterSuccessfulInstallDoesNothing(testCase)
            [services,state]=fixture;
            state('Inventory')=missingCalibrator;
            WorkflowSupportInternal.ProjectDependencies.run("install",services);
            report=WorkflowSupportInternal.ProjectDependencies.run("install",services);
            testCase.verifyTrue(report.Ready);
            testCase.verifyEqual(state('Installs'),1);
        end
        function publicCheckLeavesBaseWorkspaceUnchanged(testCase)
            before=evalin('base','who');
            evalc('checkProjectDependencies; checkProjectDependencies;');
            testCase.verifyEqual(evalin('base','who'),before);
        end
    end
end

function inventory=completeInventory
catalog=WorkflowSupportInternal.ProjectDependencies.catalog;
inventory=struct('Products',catalog.Name(catalog.Kind=="Product"), ...
    'Release',"2026b",'AddonsKnown',true, ...
    'Addons',table(catalog.Name(7),catalog.Identifier(7),true, ...
        'VariableNames',{'Name','Identifier','Enabled'}), ...
    'JoystickLibrary',"fixture/library.slx",'JavaAvailable',true, ...
    'Messages',strings(0,1));
end
function inventory=missingCalibrator
inventory=completeInventory;
inventory.Addons(:,:)=[];
inventory.JoystickLibrary="";
end
function [services,state]=fixture
state=containers.Map('KeyType','char','ValueType','any');
state('Inventory')=completeInventory; state('Installs')=0; state('Windows')=0;
state('Identifiers')=strings(0,1); state('FailInstall')=false; state('FailUI')=false;
services=struct('Inventory',@()state('Inventory'), ...
    'IsBatch',@()false,'InitializeJava',@()[], ...
    'InstallJoystick',@()installFixture(state),'OpenAddOns',@(ids)openFixture(state,ids));
end
function installFixture(state)
state('Installs')=state('Installs')+1;
if state('FailInstall'), error('DependencyTest:Offline','Offline fixture'); end
state('Inventory')=completeInventory; %#ok<NASGU> Update the shared handle map.
end
function openFixture(state,identifiers)
state('Windows')=state('Windows')+1;
state('Identifiers')=identifiers;
if state('FailUI'), error('DependencyTest:NoUI','No UI fixture'); end
end
