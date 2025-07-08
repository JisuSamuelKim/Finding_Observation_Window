%=====================================================================================
%
%                           Finding_observation_windows.m
%
%=====================================================================================
% 
% Copyright (c) 2025-07-04, Jisu Samuel Kim
% All rights reserved.
%
% Requirements:
% - AGI STK version 11
% - Valid TLE file for satellite tracking
%
% Description:
% This code was developed to identify the optimal observation windows
% for a specific satellite from a ground location with known latitude
% and longitude coordinates.
%
% The following observation conditions are applied:
% - The ground site must be in darkness, typically darker than nautical dawn.
% - The satellite must not enter the Earth's penumbra.
% - Both the ground site and the satellite must maintain an elevation angle
% of at least 60 degrees above the local horizon during observation.
%
% Please report any issues or suggestions.
%
%=====================================================================================
  
    clear;clc;close all;

    tic;

    % Setting
    Start_time = '26 Aug 2025 11:20:58'; %DD MMM YYYY hh:mm:ss.sss
    Stop_time = '26 Aug 2025 11:41:11';
    
    TLEfilesPath = 'C:\Users\User\Desktop\KITSAT3.txt';
    TLEfilename = 'KITSAT3.txt';

    Latitude_of_Observatory = 37.4542;
    Longitude_of_Observatory = 126.953;
    Altitude_of_Observatory = 0.0;

    % Start New STK
    uiApplication = actxserver('STK11.application');
    uiApplication.Visible = 1;

    uiApplication = actxGetRunningServer('STK11.application'); % Connect to running instance of STK
    root = uiApplication.Personality2; %Get the root object

    % IAgStkObjectRoot root: STK Object Model Root
    root.NewScenario('KITSAT');

    %%%%% interact with scenario %%%%%
    sc = root.CurrentScenario;
    sc.SetTimePeriod(Start_time, Stop_time);
    sc.StartTime = Start_time;
    sc.StopTime = Stop_time;

    time_setting = sprintf('SetAnimation * StartTimeOnly "%s" TimeStep 1 RefreshDelta 0.01 RefreshMode RefreshDelta', Start_time);
    root.ExecuteCommand(time_setting);
    root.ExecuteCommand('Animate * Reset');

    % Read TLE
    fileID = fopen(TLEfilename, 'r');
    line1 = fgetl(fileID);  % Satellite name
    line2 = fgetl(fileID);  % TLE Line1
    line3 = fgetl(fileID);  % TLE Line2
    fclose(fileID);
    Satellite_catalog_number = line2(3:7);

    % TLE Print
    fprintf('TLE data:\n');
    fprintf('Name: %s\n', line1);
    fprintf('Line1: %s\n', line2);
    fprintf('Line2: %s\n', line3);

     % Apply TLE
    Apply_TLE = sprintf('ImportTLEfile * "%s" AutoPropagate On Merge On', TLEfilesPath);
    root.ExecuteCommand(Apply_TLE);
    Satellite = root.CurrentScenario.Children.Item(sprintf('tle-%s', Satellite_catalog_number));
    
    % Settings for satellite in sunlight
    lighting = Satellite.Graphics.Lighting;
    sunlight = lighting.Sunlight;
    sunlight.Visible = true;
    sunlight.Color = 65535; % Yellow
    sunlight.LineWidth = 3;
    %S ettings for satellite in penumbra
    penumbra = lighting.Penumbra;
    penumbra.Visible = true;
    penumbra.Color = 42495; % Orange
    penumbra.LineWidth = 2;
    % Settings for satellite in umbra
    umbra = lighting.Umbra;
    umbra.Visible = true;
    umbra.Color = 255; % Red
    
    % Add the Sun and extract subsolar point position
    planet = sc.Children.New('ePlanet', 'Sun');     
    
    For_Sun = planet.DataProviders.Item('Apparent LLR State').Group.Item('Fixed').Exec(Start_time,Stop_time,1);
    SunTime = For_Sun.DataSets.GetDataSetByName('Time').GetValues;
    SunLat = For_Sun.DataSets.GetDataSetByName('Lat').GetValues;
    SunLon = For_Sun.DataSets.GetDataSetByName('Lon').GetValues;

    For_Sat = Satellite.DataProviders.Item('LLA State').Group.Item('Fixed').Exec(Start_time,Stop_time,1);
    SatTime = For_Sat.DataSets.GetDataSetByName('Time').GetValues;
    SatLat = For_Sat.DataSets.GetDataSetByName('Lat').GetValues;
    SatLon = For_Sat.DataSets.GetDataSetByName('Lon').GetValues;

    % Add Observatory
    facility = root.CurrentScenario.Children.New('eFacility', 'Observatory');
    facility.Position.AssignGeodetic(Latitude_of_Observatory, Longitude_of_Observatory, Altitude_of_Observatory);
    facility.UseTerrain = true;
    facility.HeightAboveGround = .0;   % [km]

    areaTarget = root.CurrentScenario.Children.New('eAreaTarget', '60deg');
    areaTarget.AreaType = 'eEllipse';
    ellipse = areaTarget.AreaTypeData;
    ellipse.SemiMajorAxis = 4490.149; % 60deg range[km] / Horizon 9999.34km / Civil dawn 10674.2km / Nautical dawn 11341.3km / Astronomical dawn 12017.6km
    ellipse.SemiMinorAxis = 4490.149; % [km]
    ellipse.Bearing = 0; % [deg]
    areaTarget.Position.AssignGeodetic(Latitude_of_Observatory, Longitude_of_Observatory, Altitude_of_Observatory);
        
    % If you want to add the observatory sensor...
    % Sensor = facility.Children.New('eSensor', '60deg');
    % Sensor.Pattern.ConeAngle = 60;
    
    result_points = {};
    index = 1;

    for i = 1:length(SatLon)
        fprintf('%s\n', SunTime{i})
     
        %%%%%%%%%%%%%%%%%%%%%%% Temporarily blocked section for performance (speed) improvement (From 1 to 3) %%%%%%%%%%%%%%%%%%%%%%%

        % % 1. Add Satellite at the target time
        % if root.CurrentScenario.Children.Contains('ePlace', 'Current_Sat')
        %     Satellite_at_the_target_time = root.CurrentScenario.Children.GetElements('ePlace').Item('Current_Sat');
        %     Satellite_at_the_target_time.Position.AssignGeodetic(SatLat{i}(1), SatLon{i}(1), 0);
        %     Satellite_at_the_target_time.UseTerrain = true;
        %     Satellite_at_the_target_time.HeightAboveGround = .0;   % [km]
        % else
        %     Satellite_at_the_target_time = root.CurrentScenario.Children.New('ePlace', 'Current_Sat');
        %     Satellite_at_the_target_time.Position.AssignGeodetic(SatLat{i}(1), SatLon{i}(1), 0);
        %     Satellite_at_the_target_time.UseTerrain = true;
        %     Satellite_at_the_target_time.HeightAboveGround = .0;   % [km]
        % end
        % 
        % % 2. Finding and tracking the area of nautical dawn
        % if root.CurrentScenario.Children.Contains('eAreaTarget', 'Nautical_dawn')
        %     areaTarget = root.CurrentScenario.Children.GetElements('eAreaTarget').Item('Nautical_dawn');
        %     areaTarget.AreaType = 'eEllipse';
        %     ellipse = areaTarget.AreaTypeData;
        %     ellipse.SemiMajorAxis = 11341.3; % [km]
        %     ellipse.SemiMinorAxis = 11341.3; % [km]
        %     ellipse.Bearing = 0; % [deg]
        %     areaTarget.Position.AssignGeodetic(SunLat{i}(1), SunLon{i}(1), 0); % Lat / Lon / Alt
        % else 
        %     areaTarget = root.CurrentScenario.Children.New('eAreaTarget', 'Nautical_dawn');
        %     areaTarget.AreaType = 'eEllipse';
        %     ellipse = areaTarget.AreaTypeData;
        %     ellipse.SemiMajorAxis = 11341.3; % [km]
        %     ellipse.SemiMinorAxis = 11341.3; % [km]
        %     ellipse.Bearing = 0; % [deg]
        %     areaTarget.Position.AssignGeodetic(SunLat{i}(1), SunLon{i}(1), 0); % Lat / Lon / Alt
        % end
        % 
        % % 3. Finding and tracking the area of satellite's penumbra & umbra
        % if root.CurrentScenario.Children.Contains('eAreaTarget', 'Penumbra_of_satellite')
        %     areaTarget = root.CurrentScenario.Children.GetElements('eAreaTarget').Item('Penumbra_of_satellite');
        %     areaTarget.AreaType = 'eEllipse';
        %     ellipse = areaTarget.AreaTypeData;
        %     ellipse.SemiMajorAxis = 12870.3085; % [km]
        %     ellipse.SemiMinorAxis = 12870.3085; % [km]
        %     ellipse.Bearing = 0; % [deg]
        %     areaTarget.Position.AssignGeodetic(SunLat{i}(1), SunLon{i}(1), 0); % Lat / Lon / Alt
        % else 
        %     areaTarget = root.CurrentScenario.Children.New('eAreaTarget', 'Penumbra_of_satellite');
        %     areaTarget.AreaType = 'eEllipse';
        %     ellipse = areaTarget.AreaTypeData;
        %     ellipse.SemiMajorAxis = 12870.3085; % [km]
        %     ellipse.SemiMinorAxis = 12870.3085; % [km]
        %     ellipse.Bearing = 0; % [deg]
        %     areaTarget.Position.AssignGeodetic(SunLat{i}(1), SunLon{i}(1), 0); % Lat / Lon / Alt
        % end
        
        % 4. Finding the satellite position that meet the condition
        % Reference point
        point1 = [Latitude_of_Observatory, Longitude_of_Observatory]; % Position of observatory

        % Set range [km]
        X = 4490.149; % 60deg range[km] from the position of observatory
        Y = 11341.3; % Nautical dawn range[km] from the subsolar point
        Z = 12870.3085; % Penumbra range[km] from the subsolar point

        % Radius of the Earth
        Radius_of_the_Earth = 6371; % [km]

        % A cell array to store the points that meet the condition
        valid_points{i} = {{SatTime(i), SatLat(i), SatLon(i)}};
    
        % 5. Calculation
        lat_rad{i} = deg2rad(SatLat{i});
        %% Range from the point1
        phi1_1{i} = deg2rad(point1(1));
        phi2_1{i} = deg2rad(SatLat{i});
        delta_phi_1{i} = deg2rad(point1(1) - SatLat{i});
        delta_lambda_1{i} = deg2rad(point1(2) - SatLon{i});
        dist1{i} = 2 * Radius_of_the_Earth * asin(sqrt((1-cos(delta_phi_1{i})+(cos(phi1_1{i}) * cos(phi2_1{i}))*(1-cos(delta_lambda_1{i})))/(2)));
        
        %% Range from the point2
        phi1_2{i} = deg2rad(point1(1));
        phi2_2{i} = deg2rad(SunLat{i});
        delta_phi_2{i} = deg2rad(point1(1) - SunLat{i});
        delta_lambda_2{i} = deg2rad(point1(2) - SunLon{i});
        dist2{i} = 2 * Radius_of_the_Earth * asin(sqrt((1-cos(delta_phi_2{i})+(cos(phi1_2{i}) * cos(phi2_2{i}))*(1-cos(delta_lambda_2{i})))/(2)));

        %% Range from the point3         
        phi1_3{i} = deg2rad(SatLat{i});
        phi2_3{i} = deg2rad(SunLat{i});
        delta_phi_3{i} = deg2rad(SatLat{i} - SunLat{i});
        delta_lambda_3{i} = deg2rad(SatLon{i} - SunLon{i});
        dist3{i} = 2 * Radius_of_the_Earth * asin(sqrt((1-cos(delta_phi_3{i})+(cos(phi1_3{i}) * cos(phi2_3{i}))*(1-cos(delta_lambda_3{i})))/(2)));
        
        %% Evaluate the condition
        if (dist1{i} <= X) && (dist2{i} >= Y) && (dist3{i} <= Z)
           result_points{index} = valid_points{i}{1}; % store only the points that meet the condition
           index = index + 1;
        end

    end
    toc;



for i = 1:length(result_points)
    interest_time{i} = result_points{1, i}{1, 1};
    interest_latitude{i} = result_points{1, i}{1, 2};
    interest_longitude{i} = result_points{1, i}{1, 3};

    Final_result{i} = {interest_time{i}, interest_latitude{i}, interest_longitude{i}};
end

fid = fopen('Final_result.txt', 'w');
fprintf(fid, 'Time(UTC)                      Lat of Sat Lon of Sat\n');
if isempty(result_points)
    fprintf(fid, 'No satifactory value exists.\n');
else
    for i=1:length(Final_result)-1
            for j=1:length(Final_result{i})
                item = Final_result{i}{j};
                item = item{1};
                %if isnumeric(item)
                    %fprintf(fid, '%g\t', item);
                    fprintf(fid, ['%-28s\t%10s\t%10s\t%-8s\t%-28s\t%10s\t%10s\t%-8s\n'], item);
                %elseif ischar(item) || isstring(item)
                %    fprintf(fid, '%s\t', item);
                %end
            end
        
            if i == 1 || i+1 == length(Final_result)
                fprintf(fid, 'Targ');
            else
               t_after = juliandate(datetime(Final_result{i+1}{1}, 'InputFormat', 'dd MMM yyyy HH:mm:ss.SSS', 'Locale', 'en_US'));
               t_current = juliandate(datetime(Final_result{i}{1}, 'InputFormat', 'dd MMM yyyy HH:mm:ss.SSS', 'Locale', 'en_US'));
               t_before = juliandate(datetime(Final_result{i-1}{1}, 'InputFormat', 'dd MMM yyyy HH:mm:ss.SSS', 'Locale', 'en_US'));
               dt_after = (t_after - t_current) * 86400;
               dt_before = (t_current - t_before) * 86400; 
                    if dt_before < 5.0 && dt_after < 5.0 % 5 seconds
                        fprintf(fid, 'Pass');
                    else
                        fprintf(fid, 'Targ');
                    end
            end

        fprintf(fid, '\n');
    end
end
fclose(fid);

fileread = 'Final_result.txt';
lines1 = readlines(fileread);

target_lines = lines1(contains(lower(lines1), 'targ'));

n = length(target_lines);
combined_lines = strings(n/2, 1);

for i=1:2:n
    combined_lines((i+1)/2) = target_lines(i) + "   " + target_lines(i+1);
end

writelines(combined_lines, 'Filtered_result.txt');

lines2 = readlines("Filtered_result.txt");
number_of_lines = n/2;
for i=1:number_of_lines
    before_str{i} = extractBetween(lines2{i}, 1, 23);
    after_str{i} = extractBetween(lines2{i}, 96, 119);

    before_time(i) = juliandate(datetime(before_str{i}, 'InputFormat', 'dd MMM yyyy HH:mm:ss.SS', 'Locale', 'en_US'));
    after_time(i) = juliandate(datetime(after_str{i}, 'InputFormat', 'dd MMM yyyy HH:mm:ss.SS', 'Locale', 'en_US'));
    time_difference(i) = (after_time(i) - before_time(i)) * 86400;
end

merging_lines = strings(n, 1);

for i = 1:number_of_lines
    %merging_lines(i) = lines2(i) + "   " + string(floor(time_difference(i))) + "sec";
    merging_lines(i) = before_str{i} + "   " + after_str{i} + "   " + string(floor(time_difference(i)));
end

msg = sprintf("************************************************************************\n\n" + "                     Finding Observation Window\n\n" + "Target : " + line1 + "\n" + "Start time : " + Start_time + "\n" + "Stop time : " + Stop_time + "\n\n" + "Observatory Info\n" + "Latitude : " + Latitude_of_Observatory + "\n" + "Longitude : " + Longitude_of_Observatory + "\n\n" + "Reference time (Data generation) : " + datestr(datetime('now', 'Timezone', 'UTC')) + " (UTC)" + "\n\n" + ...
    "************************************************************************\n");
msg_lines = splitlines(string(msg));

header = 'Acquisition Time(UTC)       Loss Time(UTC)                Duration(sec)';
End_msg = "                                    END";
full_output = [msg_lines; header; merging_lines; End_msg];
if isempty (merging_lines)
    merging_lines = "No satifactory value exists.";
    full_output = [msg_lines; header; merging_lines; End_msg];
end
writelines(full_output, "Result.txt");


delete('Final_result.txt');
delete('Filtered_result.txt');