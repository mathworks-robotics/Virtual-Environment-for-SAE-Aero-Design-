classdef ProjectDependencies
    % Dependency inventory and bounded installation; never alters models/data.
    properties (Constant)
        JoystickVersion = "1.1.1"
    end
    methods (Static)
        function catalog = catalog
            name=["MATLAB";"Simulink";"Aerospace Blockset";"Aerospace Toolbox"; ...
                "UAV Toolbox";"Simulink 3D Animation";"Simulation 3D Joystick Calibrator"; ...
                "MATLAB Support for OpenJDK"; ...
                "Simulink 3D Animation Interface for Unreal Engine Projects"];
            kind=[repmat("Product",6,1);"AddOn";"JavaRuntime";"AuthoringSupport"];
            identifier=["ML";"SL";"AE";"AT";"UV";"VR"; ...
                "68474f33-3a03-45a9-ac67-52f83d9dad3a";"MLJRE";"SL_3D_ANIMATION"];
            required=[true(8,1);false];
            catalog=table(name,kind,identifier,required, ...
                'VariableNames',{'Name','Kind','Identifier','Required'});
            catalog.RequiredVersion=repmat("",height(catalog),1);
            catalog.RequiredVersion(kind=="AddOn")=WorkflowSupportInternal.ProjectDependencies.JoystickVersion;
        end

        function report = inspect(inventory)
            items=WorkflowSupportInternal.ProjectDependencies.catalog;
            items.Status=repmat("Missing",height(items),1);
            items.Version=repmat("",height(items),1);
            items.InstalledNow=false(height(items),1);
            items.Action=repmat("Install using Home > Add-Ons for this MATLAB release.",height(items),1);
            for index=1:height(items)
                named=strcmpi(string(inventory.Addons.Name),items.Name(index));
                identified=strcmpi(string(inventory.Addons.Identifier),items.Identifier(index));
                versionRows=identified & inventory.Addons.Enabled;
                if ~any(versionRows), versionRows=identified; end
                if any(versionRows) && ismember('Version',inventory.Addons.Properties.VariableNames)
                    items.Version(index)=join(unique(string(inventory.Addons.Version(versionRows))),", ");
                end
                if items.Kind(index)=="Product"
                    if any(strcmpi(inventory.Products,items.Name(index)))
                        items.Status(index)="Available";
                        items.Action(index)="";
                        if isfield(inventory,'ProductVersions')
                            items.Version(index)=inventory.ProductVersions(find(strcmpi(inventory.Products,items.Name(index)),1));
                        end
                    end
                elseif items.Kind(index)=="JavaRuntime"
                    if inventory.JavaAvailable
                        items.Status(index)="Available";
                        items.Action(index)="Use the current MATLAB Java runtime; do not replace its configuration.";
                    elseif any(identified & inventory.Addons.Enabled)
                        items.Status(index)="PendingInitialization";
                        items.Action(index)="OpenJDK is enabled. Run checkProjectDependencies(Mode=""install"") to initialize Java.";
                    elseif any(identified)
                        items.Status(index)="Disabled";
                        items.Action(index)="Enable MATLAB Support for OpenJDK in Add-Ons, then retry dependency setup.";
                    elseif any(named)
                        items.Status(index)="Unverified";
                        items.Action(index)="Review the OpenJDK add-on identity in Add-Ons; it will not be overwritten.";
                    elseif ~inventory.AddonsKnown
                        items.Status(index)="Unknown";
                        items.Action(index)="Add-On inventory unavailable. Check MATLAB Support for OpenJDK in Add-Ons manually.";
                    end
                elseif items.Kind(index)=="AuthoringSupport"
                    if any(identified & inventory.Addons.Enabled)
                        items.Status(index)="Available";
                    end
                    items.Action(index)="Optional Unreal project authoring support; not installed automatically.";
                else
                    if any(identified & inventory.Addons.Enabled)
                        enabled=identified & inventory.Addons.Enabled;
                        if ~ismember('Version',inventory.Addons.Properties.VariableNames) || sum(enabled)~=1
                            items.Status(index)="Unverified";
                            items.Action(index)="The installed calibrator version cannot be verified. Review it in Add-Ons.";
                        elseif string(inventory.Addons.Version(enabled))~=items.RequiredVersion(index)
                            items.Status(index)="VersionMismatch";
                            items.Action(index)="This project requires calibrator v"+items.RequiredVersion(index)+ ...
                                ". Run checkProjectDependencies(Mode=""install"") to select that exact version.";
                        elseif inventory.JoystickLibrary~=""
                            items.Status(index)="Available";
                            items.Action(index)="";
                        else
                            items.Status(index)="Unresolved";
                            items.Action(index)="Installed but library is not on the path. Repair using Add-Ons, then restart MATLAB.";
                        end
                    elseif any(identified)
                        items.Status(index)="Disabled";
                        items.Action(index)="Enable the existing calibrator in Add-Ons; no reinstall was attempted.";
                    elseif any(named) || inventory.JoystickLibrary~=""
                        items.Status(index)="Unverified";
                        items.Action(index)="Review the existing calibrator identity/path in Add-Ons; it will not be overwritten.";
                    elseif ~inventory.AddonsKnown
                        items.Status(index)="Unknown";
                        items.Action(index)="Add-On inventory unavailable. Check Add-Ons manually before installation.";
                    end
                end
            end
            report=struct('Ready',all(items.Status(items.Required)=="Available"), ...
                'Release',inventory.Release,'Items',items,'Messages',inventory.Messages);
            report.JavaVersion="";
            if isfield(inventory,'JavaVersion'), report.JavaVersion=inventory.JavaVersion; end
        end

        function report = run(mode,services)
            % Injected services keep unit tests offline and non-installing.
            if nargin<2, services=WorkflowSupportInternal.ProjectDependencies.services; end
            report=WorkflowSupportInternal.ProjectDependencies.inspect(services.Inventory());
            if mode=="check" || services.IsBatch(), return; end
            report=WorkflowSupportInternal.ProjectDependencies.prepareJava(report,services,mode=="install");
            if mode=="initialize" || report.Ready, return; end
            joystick=report.Items.Kind=="AddOn";
            if any(report.Items.Status(joystick)==["Missing","VersionMismatch"])
                try
                    services.InstallJoystick(report.Items.Status(joystick)=="VersionMismatch");
                    refreshed=WorkflowSupportInternal.ProjectDependencies.inspect(services.Inventory());
                    % Reinventory must not erase a Java initialization failure.
                    java=report.Items.Kind=="JavaRuntime";
                    refreshed.Items(java,:)=report.Items(java,:);
                    refreshed.JavaVersion=report.JavaVersion;
                    refreshed.Items.InstalledNow(joystick)=refreshed.Items.Status(joystick)=="Available";
                    refreshed.Messages=[report.Messages;refreshed.Messages];
                    refreshed.Ready=all(refreshed.Items.Status(refreshed.Items.Required)=="Available");
                    report=refreshed;
                catch exception
                    report.Messages(end+1)="Calibrator installation did not complete: "+string(exception.message);
                    switch string(exception.identifier)
                        case "VirtualEnvironment:CalibratorInUse"
                            report.Items.Action(joystick)="Save and close models using the calibrator; then retry below.";
                        case "VirtualEnvironment:EditableCalibrator"
                            report.Items.Action(joystick)="Back up the editable calibrator, then select v1.1.1 in Add-Ons.";
                        otherwise
                            report.Items.Action(joystick)="Automatic setup failed. Check your connection and retry below; use Details if it still fails.";
                    end
                end
            end
            missing=report.Items.Required & report.Items.Status~="Available";
            % A failed Java probe must offer the OpenJDK installation page,
            % including when the add-on registry claims it is already enabled.
            missing=missing & report.Items.Status~="PendingInitialization";
            if any(missing)
                report.Messages(end+1)="Complete the listed steps in MATLAB Home > Add-Ons, then run checkProjectDependencies(Mode=""install"") again.";
                try
                    services.OpenAddOns(report.Items.Identifier(missing));
                catch exception
                    report.Messages(end+1)="Could not open Add-Ons automatically: "+string(exception.message);
                end
            end
        end

        function inventory = inventory
            products=ver;
            inventory=struct('Products',string({products.Name})', ...
                'ProductVersions',string({products.Version})', ...
                'Release',string(version('-release')),'AddonsKnown',true, ...
                'Addons',table(strings(0,1),strings(0,1),strings(0,1),false(0,1), ...
                    'VariableNames',{'Name','Identifier','Version','Enabled'}), ...
                'JoystickLibrary',string(which('Simulation3DJoystickCalibratorLibrary')), ...
                'JavaAvailable',usejava('jvm'), ...
                'JavaVersion',"", ...
                'Messages',strings(0,1));
            try
                inventory.Addons=matlab.addons.installedAddons;
            catch exception
                inventory.AddonsKnown=false;
                inventory.Messages(end+1)="Add-On inventory unavailable: "+string(exception.message);
            end
            try
                environment=jenv; % Inspection only; does not initialize Java.
                match=regexp(char(environment.Version), ...
                    '(?i)(?:java|openjdk)(?:\s+version)?\s+"?([0-9][0-9._]*(?:[-+][0-9A-Za-z._]+)*)','tokens','once');
                if ~isempty(match), inventory.JavaVersion=string(match{1}); end
            catch exception
                inventory.Messages(end+1)="Java version unavailable: "+string(exception.message);
            end
        end

        function report = prepareJava(report,services,allowInstall)
            java=report.Items.Kind=="JavaRuntime";
            previousStatus=report.Items.Status(java);
            % Probe first. Add-On inventory/usejava alone can miss a runtime
            % that MATLAB can load lazily; they must not gate this command.
            try
                services.InitializeJava();
                report.Items.Status(java)="Available";
                report.Items.Action(java)="Java initialization verified for this session.";
            catch exception
                report.Items.Status(java)="InitializationFailed";
                report.Items.Action(java)="Complete MATLAB Support for OpenJDK setup, then run checkProjectDependencies(Mode=""install"").";
                if allowInstall && previousStatus=="Missing"
                    try
                        services.InstallJava();
                        % An installer exit alone does not prove Java works.
                        services.InitializeJava();
                        report.Items.Status(java)="Available";
                        report.Items.InstalledNow(java)=true;
                        report.Items.Action(java)="OpenJDK installed; Java initialization verified for this session.";
                        report.Messages(end+1)="MATLAB Support for OpenJDK installed and Java initialized.";
                    catch installException
                        report.Messages(end+1)="Automatic OpenJDK setup did not complete: "+string(installException.message);
                    end
                end
                if report.Items.Status(java)~="Available"
                    report.Messages(end+1)="Java initialization did not complete: "+string(exception.message);
                    report.Messages(end+1)="Complete any MATLAB sign-in or Windows permission prompts. Installation is verified by retrying Java; opening Add-Ons alone is not success.";
                end
            end
            if report.Items.Status(java)=="Available"
                % Read actual versions after lazy initialization or installation.
                try
                    refreshed=WorkflowSupportInternal.ProjectDependencies.inspect(services.Inventory());
                    report.Items.Version(java)=refreshed.Items.Version(java);
                    report.JavaVersion=refreshed.JavaVersion;
                catch exception
                    report.Messages(end+1)="Installed version could not be read: "+string(exception.message);
                end
            end
            report.Ready=all(report.Items.Status(report.Items.Required)=="Available");
        end

        function lines = summary(report)
            % Keep the Command Window brief; Messages retains diagnostics.
            release="R"+erase(string(report.Release),"R");
            items=report.Items;
            lines="Virtual Environment - Software setup ("+release+")";
            products=items.Kind=="Product" & items.Required;
            if all(items.Status(products)=="Available")
                lines(end+1)="  MATLAB and required toolboxes: ready.";
            else
                for index=find(products & items.Status~="Available").'
                    lines(end+1)="  "+items.Name(index)+": missing. Install in Home > Add-Ons ("+release+")."; %#ok<AGROW>
                end
            end
            for index=find(items.Required & ~products).'
                version=items.Version(index);
                if items.Kind(index)=="AddOn"
                    label="Joystick Calibrator";
                    if version~="", label=label+" v"+version; end
                else
                    label="OpenJDK support";
                    if version~="", label=label+" v"+version; end
                    if report.JavaVersion~=""
                        if version=="", label="Java "+report.JavaVersion;
                        else, label=label+" (Java "+report.JavaVersion+")"; end
                    end
                end
                status=items.Status(index);
                if status=="Available"
                    outcome="ready";
                    if items.InstalledNow(index), outcome="installed"; end
                    lines(end+1)="  "+label+": "+outcome+"."; %#ok<AGROW>
                    continue
                end
                action=items.Action(index);
                switch status
                    case "VersionMismatch"
                        outcome="v"+items.RequiredVersion(index)+" required";
                        if startsWith(action,"This project requires")
                            action="Retry below to select v"+items.RequiredVersion(index)+".";
                        end
                    case "Missing"
                        outcome="not installed";
                        if items.Kind(index)=="AddOn"
                            if startsWith(action,"Install using")
                                action="Retry below to install required v"+items.RequiredVersion(index)+".";
                            end
                        else
                            action="Retry below; approve the Windows permission prompt if shown.";
                        end
                    case "Disabled"
                        outcome="disabled";
                        action="Enable in Home > Add-Ons, then retry below.";
                    case "PendingInitialization"
                        outcome="Java not initialized";
                        action="Retry below to initialize Java.";
                    case "InitializationFailed"
                        outcome="Java setup incomplete";
                        action="Complete MATLAB Support for OpenJDK in Home > Add-Ons, then retry below.";
                    case "Unresolved"
                        outcome="library unavailable";
                        action="Repair the calibrator in Home > Add-Ons, then retry below.";
                    otherwise
                        outcome="installation not verified";
                        action="Review this dependency in Home > Add-Ons, then retry below.";
                end
                lines(end+1)="  "+label+": "+outcome+"."; %#ok<AGROW>
                lines(end+1)="    Action: "+action; %#ok<AGROW>
            end
            if ~report.Ready
                lines(end+1)="  Retry in interactive MATLAB: checkProjectDependencies(Mode=""install"")";
                if ~isempty(report.Messages)
                    lines(end+1)="  Details: checkProjectDependencies(Mode=""details"")";
                end
            end
        end

        function initializeJava
            % Warm up MATLAB's selected JVM, never change jenv or environment.
            % The local result avoids creating ans in the base workspace.
            persistent initialized
            if isequal(initialized,true), return; end
            javaProbe=java.lang.String('');
            if ~isa(javaProbe,'java.lang.String') || ~usejava('jvm')
                error('VirtualEnvironment:JavaInitializationFailed', ...
                    'MATLAB did not initialize its selected Java runtime.');
            end
            initialized=true;
        end

        function installJoystick(allowVersionReplacement)
            arguments
                allowVersionReplacement (1,1) logical = false
            end
            % Owner-requested version pin; verify the exact File Exchange plan.
            % Switching another version is explicit; never force conflicts.
            if isempty(which('mpminstall')) || isMATLABReleaseOlderThan('R2026b')
                error('VirtualEnvironment:AddOnsInstallRequired', ...
                    'Install Simulation 3D Joystick Calibrator using MATLAB Home > Add-Ons.');
            end
            % File Exchange renamed its installable package to source in 1.1.1.
            % The UUID and version still identify the reviewed calibrator.
            name="source";
            identifier="68474f33-3a03-45a9-ac67-52f83d9dad3a";
            packageVersion=WorkflowSupportInternal.ProjectDependencies.JoystickVersion;
            replacementRoots=strings(0,1);
            if allowVersionReplacement
                installed=mpmlist;
                for index=1:numel(installed)
                    if string(installed(index).ID)==identifier
                        assert(~installed(index).Editable,'VirtualEnvironment:EditableCalibrator', ...
                            'Preserve the editable calibrator installation before selecting v1.1.1 in Add-Ons.');
                        replacementRoots(end+1,1)=string(installed(index).PackageRoot); %#ok<AGROW>
                    end
                end
                assert(~bdIsLoaded('Simulation3DJoystickCalibratorLibrary'), ...
                    'VirtualEnvironment:CalibratorInUse', ...
                    'Save and close models using the calibrator library before switching to v1.1.1.');
            end
            specifier=name+"@"+packageVersion+"@"+identifier;
            fprintf('Virtual Environment - Joystick Calibrator v%s: installing...\n',packageVersion);
            preview=mpminstall(specifier,DryRun=true,Prompt=false, ...
                Force=false,AllowVersionReplacement=allowVersionReplacement,InstallDependencies=false,Verbosity="quiet");
            fileExchange=matlab.mpm.FileExchange;
            if numel(preview)~=1 || string(preview.Name)~=name || string(preview.ID)~=identifier || ...
                    string(preview.DisplayName)~="Simulation 3D Joystick Calibrator" || ...
                    string(preview.Version)~=packageVersion || ...
                    string(preview.Repository.Location)~=fileExchange
                error('VirtualEnvironment:UnexpectedDependencyPlan', ...
                    'The calibrator installation plan differs from the reviewed package. Review it in Add-Ons.');
            end
            for root=replacementRoots.'
                WorkflowSupportInternal.ProjectDependencies.archiveCalibrator(root);
            end
            mpminstall(specifier,Prompt=false,Force=false, ...
                AllowVersionReplacement=allowVersionReplacement,InstallDependencies=false,Verbosity="quiet");
        end

        function archive = archiveCalibrator(packageRoot)
            % Package replacement can delete the old package's files.
            % Retain and verify them before allowing the package manager to act.
            packageRoot=string(packageRoot);
            work=fullfile(currentProject().RootFolder,'Work','DependencySetup');
            if ~isfolder(work), mkdir(work); end
            archive=string(tempname(work));
            copyfile(packageRoot,archive);
            files=dir(fullfile(packageRoot,'**','*'));
            files=files(~[files.isdir]);
            for index=1:numel(files)
                source=string(fullfile(files(index).folder,files(index).name));
                destination=fullfile(archive,extractAfter(source,strlength(packageRoot)+1));
                assert(isfile(destination) && ...
                    isequal(WorkflowSupportInternal.ProjectDependencies.packageFileHash(source), ...
                    WorkflowSupportInternal.ProjectDependencies.packageFileHash(destination)), ...
                    'VirtualEnvironment:CalibratorBackupFailed', ...
                    'Existing calibrator backup could not be verified; no version switch was attempted.');
            end
            fprintf('  Calibrator backup saved in Work/DependencySetup.\n');
        end

        function hash = packageFileHash(file)
            stream=fopen(file,'rb');
            assert(stream>=0,'VirtualEnvironment:CalibratorBackupRead','Cannot read package file: %s',file);
            closeStream=onCleanup(@()fclose(stream));
            digest=WorkflowSupportInternal.Sha256;
            while ~feof(stream), digest.update(fread(stream,1024*1024,'*uint8')); end
            hash=digest.digest;
        end

        function installJava
            % The standalone MathWorks installer handles support packages.
            % In-product mpminstall handles File Exchange packages instead.
            assert(ispc && ~batchStartupOptionUsed, ...
                'VirtualEnvironment:InteractiveOpenJDKRequired', ...
                'Install MATLAB Support for OpenJDK through Home > Add-Ons on this platform.');
            environment=jenv;
            assert(string(environment.Status)~="loaded" && ...
                (ismissing(string(environment.Home)) || strlength(string(environment.Home))==0), ...
                'VirtualEnvironment:ExistingJavaConfiguration', ...
                'An existing Java configuration needs repair in Add-Ons; it was preserved.');
            project=matlab.project.rootProject;
            assert(~isempty(project),'VirtualEnvironment:ProjectRequired', ...
                'Open Virtual_Environment.prj before installing dependencies.');
            work=fullfile(project.RootFolder,'Work','DependencySetup');
            if ~isfolder(work), mkdir(work); end
            stage=string(tempname(work));
            mkdir(stage);
            executable=fullfile(stage,'mpm.exe');
            fprintf('Virtual Environment - OpenJDK for MATLAB R%s: installing... Approve the Windows permission prompt if shown.\n',version('-release'));
            % MATLAB websave uses the native HTTP service; no Java is required.
            websave(executable,'https://www.mathworks.com/mpm/win64/mpm', ...
                weboptions(Timeout=120,ContentType='binary'));
            release=matlabRelease;
            releaseName="R"+string(version('-release'));
            if release.Update>0, releaseName=releaseName+"U"+string(release.Update); end
            argumentsText=WorkflowSupportInternal.ProjectDependencies.openJDKArguments(matlabroot,releaseName);
            % ShellExecute permits Windows to request elevation. Do not modify
            % the MATLAB process environment, jenv, or support-package location.
            startInfo=System.Diagnostics.ProcessStartInfo;
            startInfo.FileName=char(executable);
            startInfo.Arguments=char(argumentsText);
            startInfo.WorkingDirectory=char(stage);
            startInfo.UseShellExecute=true;
            startInfo.Verb='runas';
            startInfo.WindowStyle=System.Diagnostics.ProcessWindowStyle.Hidden;
            process=System.Diagnostics.Process.Start(startInfo);
            disposeProcess=onCleanup(@()process.Dispose);
            while ~process.WaitForExit(200)
                drawnow;
            end
            assert(process.ExitCode==0,'VirtualEnvironment:OpenJDKInstallFailed', ...
                'MathWorks installer exited with code %d. Setup files are in %s.',process.ExitCode,stage);
            clear disposeProcess
            % Only the downloaded executable is removed. Keep installer logs.
            delete(executable);
        end

        function command = openJDKArguments(destination,release)
            destination=string(destination); release=string(release);
            assert(isscalar(destination) && strlength(destination)>0 && ...
                ~contains(destination,["""",newline,char(13)]) && ...
                isscalar(release) && ~isempty(regexp(char(release),'^R20[0-9]{2}[ab](U[0-9]+)?$','once')), ...
                'VirtualEnvironment:OpenJDKInstallArguments','Invalid MATLAB installation destination or release.');
            command="install --release="+release+" --destination="""+destination+ ...
                """ --products=MATLAB_Support_for_OpenJDK --accept-vendor-licenses";
        end

        function openAddOns(identifiers)
            % MATLAB has no public Add-Ons Explorer launch API. Keep this
            % release-sensitive UI adapter isolated; run() provides text fallback.
            if batchStartupOptionUsed
                error('VirtualEnvironment:InteractiveAddOnsRequired', ...
                    'Open Home > Add-Ons in an interactive MATLAB session.');
            end
            if isscalar(identifiers)
                matlab.internal.addons.launchers.showExplorer( ...
                    "SAEAeroDesignDependencies","identifier",identifiers);
            else
                matlab.internal.addons.launchers.showExplorer( ...
                    "SAEAeroDesignDependencies","identifiers",cellstr(identifiers));
            end
        end

        function services = services
            services=struct( ...
                'Inventory',@WorkflowSupportInternal.ProjectDependencies.inventory, ...
                'IsBatch',@batchStartupOptionUsed, ...
                'InitializeJava',@WorkflowSupportInternal.ProjectDependencies.initializeJava, ...
                'InstallJava',@WorkflowSupportInternal.ProjectDependencies.installJava, ...
                'InstallJoystick',@WorkflowSupportInternal.ProjectDependencies.installJoystick, ...
                'OpenAddOns',@WorkflowSupportInternal.ProjectDependencies.openAddOns);
        end
    end
end
