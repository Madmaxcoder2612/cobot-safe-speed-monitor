% build_top_level.m
% Wires the Stateflow chart in 'sls_monitor' to inputs and outputs:
%   From Workspace: ts_vA, ts_vB, ts_reset  -> chart inputs vA, vB, reset
%   chart outputs   -> To Workspace: state_out, stop_out
%   max(vA,vB) -> Fcn (stopping distance in mm) -> To Workspace: dstop_out
% Run with the model open, saved, and the current folder set to the 'model' folder.

mdl = 'sls_monitor';
if ~bdIsLoaded(mdl), open_system(mdl); end
if exist([mdl '.slx'],'file'), copyfile([mdl '.slx'], [mdl '_backup2.slx']); end

chart = [mdl '/Chart'];
assert(~isempty(find_system(mdl,'SearchDepth',1,'Name','Chart')), 'Block "Chart" not found.');

% remove everything except the chart (so the script can be run twice)
blks = find_system(mdl,'SearchDepth',1,'Type','Block');
for k = 1:numel(blks)
    if ~strcmp(blks{k}, chart) && ~strcmp(blks{k}, mdl)
        delete_line(find_system(mdl,'SearchDepth',1,'FindAll','on','Type','Line'));
        break
    end
end
for k = 1:numel(blks)
    if ~strcmp(blks{k}, chart) && ~strcmp(blks{k}, mdl)
        delete_block(blks{k});
    end
end

set_param(chart,'Position',[300 80 420 200]);

% inputs
names = {'vA','vB','reset'};
for k = 1:3
    b = [mdl '/in_' names{k}];
    add_block('simulink/Sources/From Workspace', b, ...
        'VariableName', ['ts_' names{k}], 'SampleTime','0.001', ...
        'Interpolate','off', 'OutputAfterFinalValue','Holding final value', ...
        'Position',[60 60+45*k 150 90+45*k]);
    add_line(mdl, ['in_' names{k} '/1'], ['Chart/' num2str(k)], 'autorouting','on');
end

% outputs of the chart
outs = {'state_out','stop_out'};
for k = 1:2
    b = [mdl '/' outs{k}];
    add_block('simulink/Sinks/To Workspace', b, ...
        'VariableName', outs{k}, 'SaveFormat','Timeseries', ...
        'Position',[520 60+60*k 620 90+60*k]);
    add_line(mdl, ['Chart/' num2str(k)], [outs{k} '/1'], 'autorouting','on');
end

% stopping distance: d = v*0.1 + v^2/(2*6000)   (v in mm/s, d in mm; assumed values)
add_block('simulink/Math Operations/MinMax', [mdl '/vmax'], ...
    'Function','max', 'Inputs','2', 'Position',[200 250 240 290]);
add_line(mdl,'in_vA/1','vmax/1','autorouting','on');
add_line(mdl,'in_vB/1','vmax/2','autorouting','on');
add_block('simulink/User-Defined Functions/Fcn', [mdl '/stopping_distance'], ...
    'Expr','u*0.1 + u^2/(2*6000)', 'Position',[300 255 420 285]);
add_line(mdl,'vmax/1','stopping_distance/1','autorouting','on');
add_block('simulink/Sinks/To Workspace', [mdl '/dstop_out'], ...
    'VariableName','dstop_out', 'SaveFormat','Timeseries', 'Position',[520 255 620 285]);
add_line(mdl,'stopping_distance/1','dstop_out/1','autorouting','on');

set_param(mdl,'SolverType','Fixed-step','Solver','FixedStepDiscrete','FixedStep','0.001');
save_system(mdl);
disp('Done: top level built and saved. Check the model, then run tests/run_tests.m.');
