classdef ProjectDependencies
    % Dependency inventory and bounded installation; never alters models/data.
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
        end

        function report = inspect(inventory)
            items=WorkflowSupportInternal.ProjectDependencies.catalog;
            items.Status=repmat("Missing",height(items),1);
            items.Action=repmat("Install using Home > Add-Ons for this MATLAB release.",height(items),1);
            for index=1:height(items)
                named=strcmpi(string(inventory.Addons.Name),items.Name(index));
                identified=strcmpi(string(inventory.Addons.Identifier),items.Identifier(index));
                if items.Kind(index)=="Product"
                    if any(strcmpi(inventory.Products,items.Name(index)))
                        items.Status(index)="Available";
                        items.Action(index)="";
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
                        if inventory.JoystickLibrary~=""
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
        end

        function report = run(mode,services)
            % Injected services keep unit tests offline and non-installing.
            if nargin<2, services=WorkflowSupportInternal.ProjectDependencies.services; end
            report=WorkflowSupportInternal.ProjectDependencies.inspect(services.Inventory());
            if mode=="check" || services.IsBatch(), return; end
            report=WorkflowSupportInternal.ProjectDependencies.prepareJava(report,services);
            if mode=="initialize" || report.Ready, return; end
            joystick=report.Items.Kind=="AddOn";
            if report.Items.Status(joystick)=="Missing"
                try
                    services.InstallJoystick();
                    refreshed=WorkflowSupportInternal.ProjectDependencies.inspect(services.Inventory());
                    % Reinventory must not erase a Java initialization failure.
                    java=report.Items.Kind=="JavaRuntime";
                    refreshed.Items(java,:)=report.Items(java,:);
                    refreshed.Messages=[report.Messages;refreshed.Messages];
                    refreshed.Ready=all(refreshed.Items.Status(refreshed.Items.Required)=="Available");
                    report=refreshed;
                catch exception
                    report.Messages(end+1)="Calibrator installation did not complete: "+string(exception.message);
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
                'Release',string(version('-release')),'AddonsKnown',true, ...
                'Addons',table(strings(0,1),strings(0,1),false(0,1), ...
                    'VariableNames',{'Name','Identifier','Enabled'}), ...
                'JoystickLibrary',string(which('Simulation3DJoystickCalibratorLibrary')), ...
                'JavaAvailable',usejava('jvm'), ...
                'Messages',strings(0,1));
            try
                inventory.Addons=matlab.addons.installedAddons;
            catch exception
                inventory.AddonsKnown=false;
                inventory.Messages(end+1)="Add-On inventory unavailable: "+string(exception.message);
            end
        end

        function report = prepareJava(report,services)
            java=report.Items.Kind=="JavaRuntime";
            % Probe first. Add-On inventory/usejava alone can miss a runtime
            % that MATLAB can load lazily; they must not gate this command.
            try
                services.InitializeJava();
                report.Items.Status(java)="Available";
                report.Items.Action(java)="Java initialization verified for this session.";
            catch exception
                report.Items.Status(java)="InitializationFailed";
                report.Items.Action(java)="Install or repair MATLAB Support for OpenJDK using Home > Add-Ons. Then run checkProjectDependencies(Mode=""install"") to retry java.lang.String('').";
                report.Messages(end+1)="Java initialization did not complete: "+string(exception.message);
                report.Messages(end+1)="The OpenJDK page is an installation prompt, not installation success. Complete MATLAB's prompts; restart manually only if MATLAB requests it.";
            end
            report.Ready=all(report.Items.Status(report.Items.Required)=="Available");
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

        function installJoystick
            % Owner-requested version pin; verify the exact File Exchange plan.
            % Do not replace packages, register repositories, or force conflicts.
            if isempty(which('mpminstall')) || isMATLABReleaseOlderThan('R2026b')
                error('VirtualEnvironment:AddOnsInstallRequired', ...
                    'Install Simulation 3D Joystick Calibrator using MATLAB Home > Add-Ons.');
            end
            name="Simulation_3D_Joystick_Calibrator";
            identifier="68474f33-3a03-45a9-ac67-52f83d9dad3a";
            packageVersion="1.1.1";
            specifier=name+"@"+packageVersion+"@"+identifier;
            preview=mpminstall(specifier,DryRun=true,Prompt=false, ...
                Force=false,AllowVersionReplacement=false,InstallDependencies=false);
            fileExchange=matlab.mpm.FileExchange;
            if numel(preview)~=1 || string(preview.Name)~=name || string(preview.ID)~=identifier || ...
                    string(preview.Version)~=packageVersion || ...
                    string(preview.Repository.Location)~=fileExchange
                error('VirtualEnvironment:UnexpectedDependencyPlan', ...
                    'The calibrator installation plan differs from the reviewed package. Review it in Add-Ons.');
            end
            mpminstall(specifier,Prompt=false,Force=false, ...
                AllowVersionReplacement=false,InstallDependencies=false);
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
                'InstallJoystick',@WorkflowSupportInternal.ProjectDependencies.installJoystick, ...
                'OpenAddOns',@WorkflowSupportInternal.ProjectDependencies.openAddOns);
        end
    end
end
