% add_transitions.m
% Draws the default transition and the nine transitions of the SLS monitor chart
% (see DESIGN.md). Run it with the model 'sls_monitor' open and saved, with the
% current folder set to the 'model' folder.

modelName = 'sls_monitor';
if ~bdIsLoaded(modelName), open_system(modelName); end

% backup of the saved file, in case something goes wrong
if exist([modelName '.slx'],'file')
    copyfile([modelName '.slx'], [modelName '_backup.slx']);
end

rt = sfroot;
ch = rt.find('-isa','Stateflow.Chart','Path',[modelName '/Chart']);
assert(~isempty(ch), 'Chart block "Chart" not found in %s', modelName);

sN = ch.find('-isa','Stateflow.State','Name','Normal');
sW = ch.find('-isa','Stateflow.State','Name','Warning');
sS = ch.find('-isa','Stateflow.State','Name','SafeStop');
sF = ch.find('-isa','Stateflow.State','Name','Fault');
assert(~isempty(sN) && ~isempty(sW) && ~isempty(sS) && ~isempty(sF), ...
    'One of the four states is missing or named differently.');

% remove all existing transitions (including the loose default transition)
delete(ch.find('-isa','Stateflow.Transition'));

% layout: [left top width height]
sN.Position = [50  150 180 80];
sW.Position = [400  40 180 80];
sS.Position = [400 300 180 80];
sF.Position = [750 150 180 80];

% default transition into Normal
d = Stateflow.Transition(ch);
d.Destination = sN;
d.DestinationOClock = 0;
d.SourceEndPoint = [sN.Position(1)+sN.Position(3)/2, sN.Position(2)-40];

% shared condition pieces
ok    = 'abs(vA-vB) <= DIFF_MAX';
fault = 'abs(vA-vB) > DIFF_MAX';
vmax  = 'max(vA,vB)';
rst   = ['hasChangedTo(reset,1) && ' vmax ' < V_STILL && ' ok];

add(ch, sN, sW, ['[' ok ' && ' vmax ' > V_WARN && ' vmax ' <= V_LIM]']);
add(ch, sW, sN, ['[' ok ' && ' vmax ' <= V_WARN]']);
add(ch, sN, sS, ['[' ok ' && ' vmax ' > V_LIM]']);
add(ch, sW, sS, ['[' ok ' && ' vmax ' > V_LIM]']);
add(ch, sN, sF, ['[' fault ']']);
add(ch, sW, sF, ['[' fault ']']);
add(ch, sS, sF, ['[' fault ']']);
add(ch, sS, sN, ['[' rst ']']);
add(ch, sF, sN, ['[' rst ']']);

disp('Done: 1 default transition and 9 transitions created. Check the chart, then save with Ctrl+S.');

function add(ch, src, dst, label)
    t = Stateflow.Transition(ch);
    t.Source = src;
    t.Destination = dst;
    t.LabelString = label;
end
