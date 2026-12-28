classdef ProjectDependenciesTest < matlab.unittest.TestCase
    % Offline inventory/service contracts; never installs/uninstalls software.
    methods (Test)
        function summaryShowsVerifiedVersions(testCase)
            inventory=completeInventory;
            inventory.Addons(end+1,:)={"MATLAB Support for OpenJDK","MLJRE","26.2.3",true};
            inventory.JavaVersion="1.8.0_442-b06";
            report=WorkflowSupportInternal.ProjectDependencies.inspect(inventory);
            lines=WorkflowSupportInternal.ProjectDependencies.summary(report);
            testCase.verifyEqual(numel(lines),4);
            testCase.verifyTrue(any(contains(lines,"Joystick Calibrator v1.1.1: ready.")));
            testCase.verifyTrue(any(contains(lines,"OpenJDK support v26.2.3 (Java 1.8.0_442-b06): ready.")));
        end
        function installationSummaryRequiresSuccessfulRecheck(testCase)
            [services,state]=fixture;
            state('Inventory')=missingCalibrator;
            report=WorkflowSupportInternal.ProjectDependencies.run("install",services);
            lines=WorkflowSupportInternal.ProjectDependencies.summary(report);
            testCase.verifyTrue(any(contains(lines,"Joystick Calibrator v1.1.1: installed.")));
            testCase.verifyTrue(report.Items.InstalledNow(7));
            testCase.verifyEqual(state('Installs'),1);
        end
        function failedInstallKeepsDiagnosticsOutOfSummary(testCase)
            [services,state]=fixture;
            state('Inventory')=missingCalibrator;
            state('FailInstall')=true;
            report=WorkflowSupportInternal.ProjectDependencies.run("install",services);
            lines=WorkflowSupportInternal.ProjectDependencies.summary(report);
            testCase.verifyFalse(any(report.Items.InstalledNow));
            testCase.verifyFalse(any(contains(lines,"Offline fixture")));
            testCase.verifyTrue(any(contains(report.Messages,"Offline fixture")));
            testCase.verifyTrue(any(contains(lines,'checkProjectDependencies(Mode="install")')));
            testCase.verifyTrue(any(contains(lines,'checkProjectDependencies(Mode="details")')));
            testCase.verifyLessThanOrEqual(numel(lines),7);
            testCase.verifyTrue(any(contains(lines,"Check your connection")));
            testCase.verifyEqual(state('Installs'),1);
        end
        function mismatchSummaryNamesInstalledAndRequiredVersions(testCase)
            inventory=completeInventory;
            inventory.Addons.Version(1)="1.2.0";
            report=WorkflowSupportInternal.ProjectDependencies.inspect(inventory);
            lines=WorkflowSupportInternal.ProjectDependencies.summary(report);
            testCase.verifyTrue(any(contains(lines,"Joystick Calibrator v1.2.0: v1.1.1 required.")));
        end
        function missingToolboxSummaryNamesAction(testCase)
            inventory=completeInventory;
            inventory.Products(inventory.Products=="UAV Toolbox")=[];
            report=WorkflowSupportInternal.ProjectDependencies.inspect(inventory);
            lines=WorkflowSupportInternal.ProjectDependencies.summary(report);
            testCase.verifyTrue(any(contains(lines,"UAV Toolbox: missing. Install in Home > Add-Ons (R2026b).")));
        end
        function unverifiedJavaInstallNeverClaimsInstalled(testCase)
            [services,state]=missingJavaFixture;
            state('JavaAfterInstallWorks')=false;
            report=WorkflowSupportInternal.ProjectDependencies.run("install",services);
            lines=WorkflowSupportInternal.ProjectDependencies.summary(report);
            testCase.verifyFalse(any(report.Items.InstalledNow));
            testCase.verifyTrue(any(contains(lines,"Java setup incomplete")));
            testCase.verifyFalse(any(endsWith(lines,": installed.")));
            testCase.verifyEqual(state('JavaInstalls'),1);
        end
        function detailsReusesLastReportWithoutWorkspaceAliases(testCase)
            before=evalin('base','who');
            first=[]; savedReport=[];
            evalc('first=checkProjectDependencies(Mode="check");');
            evalc('savedReport=checkProjectDependencies(Mode="details");');
            testCase.verifyEqual(savedReport,first);
            testCase.verifyEqual(evalin('base','who'),before);
        end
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
        function newerCalibratorIsNotAcceptedAsReady(testCase)
            inventory=completeInventory;
            inventory.Addons.Version(1)="1.2.0";
            report=WorkflowSupportInternal.ProjectDependencies.inspect(inventory);
            testCase.verifyFalse(report.Ready);
            testCase.verifyEqual(report.Items.Status(7),"VersionMismatch");
            testCase.verifyEqual(report.Items.RequiredVersion(7),"1.1.1");
        end
        function newerCalibratorSwitchesToPinnedVersion(testCase)
            [services,state]=fixture;
            inventory=state('Inventory'); inventory.Addons.Version(1)="1.2.0";
            state('Inventory')=inventory;
            report=WorkflowSupportInternal.ProjectDependencies.run("install",services);
            testCase.verifyTrue(report.Ready);
            testCase.verifyTrue(state('ReplaceVersion'));
            testCase.verifyEqual(state('Installs'),1);
        end
        function olderCalibratorSwitchesToPinnedVersion(testCase)
            [services,state]=fixture;
            inventory=state('Inventory'); inventory.Addons.Version(1)="1.0.3";
            state('Inventory')=inventory;
            report=WorkflowSupportInternal.ProjectDependencies.run("install",services);
            testCase.verifyTrue(report.Ready);
            testCase.verifyTrue(state('ReplaceVersion'));
        end
        function versionMismatchCheckNeverInstalls(testCase)
            [services,state]=fixture;
            inventory=state('Inventory'); inventory.Addons.Version(1)="1.2.0";
            state('Inventory')=inventory;
            report=WorkflowSupportInternal.ProjectDependencies.run("check",services);
            testCase.verifyFalse(report.Ready);
            testCase.verifyEqual(state('Installs'),0);
        end
        function unverifiedVersionIsNotReplaced(testCase)
            [services,state]=fixture;
            inventory=state('Inventory'); inventory.Addons.Version=[];
            state('Inventory')=inventory;
            report=WorkflowSupportInternal.ProjectDependencies.run("install",services);
            testCase.verifyFalse(report.Ready);
            testCase.verifyEqual(report.Items.Status(7),"Unverified");
            testCase.verifyEqual(state('Installs'),0);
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
        function missingJavaInstallsAndInitializes(testCase)
            [services,state]=missingJavaFixture;
            report=WorkflowSupportInternal.ProjectDependencies.run("install",services);
            testCase.verifyTrue(report.Ready);
            testCase.verifyEqual(state('JavaInstalls'),1);
            testCase.verifyEqual(state('JavaChecks'),2);
            testCase.verifyEqual(state('Windows'),0);
        end
        function installerSuccessStillRequiresWorkingJava(testCase)
            [services,state]=missingJavaFixture;
            state('JavaAfterInstallWorks')=false;
            report=WorkflowSupportInternal.ProjectDependencies.run("install",services);
            testCase.verifyFalse(report.Ready);
            testCase.verifyEqual(report.Items.Status(8),"InitializationFailed");
            testCase.verifyEqual(state('JavaInstalls'),1);
            testCase.verifyEqual(state('Identifiers'),"MLJRE");
        end
        function javaInstallFailureFallsBackWithoutFalseSuccess(testCase)
            [services,state]=missingJavaFixture;
            state('FailJavaInstall')=true;
            report=WorkflowSupportInternal.ProjectDependencies.run("install",services);
            testCase.verifyFalse(report.Ready);
            testCase.verifyTrue(any(contains(report.Messages,"OpenJDK installer fixture")));
            testCase.verifyEqual(state('Identifiers'),"MLJRE");
        end
        function initializeModeNeverInstallsJava(testCase)
            [services,state]=missingJavaFixture;
            report=WorkflowSupportInternal.ProjectDependencies.run("initialize",services);
            testCase.verifyFalse(report.Ready);
            testCase.verifyEqual(state('JavaInstalls'),0);
            testCase.verifyEqual(state('Windows'),0);
        end
        function batchNeverInitializesOrInstallsJava(testCase)
            [services,state]=missingJavaFixture;
            services.IsBatch=@()true;
            report=WorkflowSupportInternal.ProjectDependencies.run("install",services);
            testCase.verifyFalse(report.Ready);
            testCase.verifyEqual(state('JavaInstalls'),0);
            testCase.verifyEqual(state('JavaChecks'),0);
        end
        function existingBrokenJavaIsNotReinstalled(testCase)
            [services,state]=missingJavaFixture;
            inventory=state('Inventory');
            inventory.Addons(end+1,:)={"MATLAB Support for OpenJDK","MLJRE","26.2.3",true};
            state('Inventory')=inventory;
            report=WorkflowSupportInternal.ProjectDependencies.run("install",services);
            testCase.verifyFalse(report.Ready);
            testCase.verifyEqual(state('JavaInstalls'),0);
            testCase.verifyEqual(state('Identifiers'),"MLJRE");
        end
        function unknownJavaInventoryDoesNotInstall(testCase)
            [services,state]=missingJavaFixture;
            inventory=state('Inventory'); inventory.AddonsKnown=false;
            state('Inventory')=inventory;
            report=WorkflowSupportInternal.ProjectDependencies.run("install",services);
            testCase.verifyFalse(report.Ready);
            testCase.verifyEqual(state('JavaInstalls'),0);
        end
        function openJDKPlanUsesCurrentReleaseAndQuotesDestination(testCase)
            command=WorkflowSupportInternal.ProjectDependencies.openJDKArguments( ...
                'C:\Program Files\MATLAB\R2026b','R2026bU2');
            testCase.verifyEqual(command, ...
                "install --release=R2026bU2 --destination=""C:\Program Files\MATLAB\R2026b"" --products=MATLAB_Support_for_OpenJDK --accept-vendor-licenses");
        end
        function unsafeInstallerDestinationIsRejected(testCase)
            testCase.verifyError(@()WorkflowSupportInternal.ProjectDependencies.openJDKArguments( ...
                "C:\MATLAB"+newline+"--products=Other",'R2026b'), ...
                'VirtualEnvironment:OpenJDKInstallArguments');
        end
    end
end

function inventory=completeInventory
catalog=WorkflowSupportInternal.ProjectDependencies.catalog;
inventory=struct('Products',catalog.Name(catalog.Kind=="Product"), ...
    'Release',"2026b",'AddonsKnown',true, ...
    'Addons',table(catalog.Name(7),catalog.Identifier(7),"1.1.1",true, ...
        'VariableNames',{'Name','Identifier','Version','Enabled'}), ...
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
state('ReplaceVersion')=false;
services=struct('Inventory',@()state('Inventory'), ...
    'IsBatch',@()false,'InitializeJava',@()[], ...
    'InstallJava',@()error('DependencyTest:UnexpectedInstall','Unexpected Java installation'), ...
    'InstallJoystick',@(replace)installFixture(state,replace),'OpenAddOns',@(ids)openFixture(state,ids));
end
function [services,state]=missingJavaFixture
[services,state]=fixture;
inventory=state('Inventory'); inventory.JavaAvailable=false;
state('Inventory')=inventory;
state('JavaInstalls')=0; state('JavaChecks')=0;
state('JavaWorks')=false; state('JavaAfterInstallWorks')=true; state('FailJavaInstall')=false;
services.InitializeJava=@()initializeJavaFixture(state);
services.InstallJava=@()installJavaFixture(state);
end
function initializeJavaFixture(state)
state('JavaChecks')=state('JavaChecks')+1;
if ~state('JavaWorks'), error('DependencyTest:Java','Java unavailable fixture'); end
end
function installJavaFixture(state)
state('JavaInstalls')=state('JavaInstalls')+1;
if state('FailJavaInstall'), error('DependencyTest:JavaInstall','OpenJDK installer fixture'); end
state('JavaWorks')=state('JavaAfterInstallWorks');
end
function installFixture(state,replace)
state('Installs')=state('Installs')+1;
state('ReplaceVersion')=replace;
if state('FailInstall'), error('DependencyTest:Offline','Offline fixture'); end
state('Inventory')=completeInventory; %#ok<NASGU> Update the shared handle map.
end
function openFixture(state,identifiers)
state('Windows')=state('Windows')+1;
state('Identifiers')=identifiers;
if state('FailUI'), error('DependencyTest:NoUI','No UI fixture'); end
end
