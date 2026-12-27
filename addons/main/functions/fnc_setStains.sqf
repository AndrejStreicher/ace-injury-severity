/*
 * Puts stains on the uniform of a unit, or takes them off again. Only on this client: setObjectTexture, never
 * setObjectTextureGlobal.
 *
 * The uniform gets a texture that fnc_drawStains draws, the game's "UI on texture". Units with the same uniform
 * and the same look share one. Textures are used again and never get more than katvis_main_stainLimit.
 *
 * katvis_main_stained holds per unit
 * 0: Selections with stains, index -> [original texture, name of ours] <HASHMAP>
 * 1: Look <ARRAY>
 * 2: Time it last changed <NUMBER>
 * 3: Time of the next look at every texture, unless something changes before <NUMBER>
 *
 * katvis_main_stainSlots holds per texture
 * 0: Number of selections that use it <NUMBER>
 * 1: What it shows <STRING>
 * 2: Original texture <STRING>
 * 3: Look, see fnc_getInjuries <ARRAY>
 * 4: Brightness of the original texture <NUMBER>
 * 5: Time it was last drawn <NUMBER>
 *
 * Left alone: units without replaceable textures, patches and name tags, screens and mirrors, textures that do not
 * exist, and everything transparent, such as selections that are hidden with color(0,0,0,0). Ours has no transparency.
 *
 * Arguments:
 * 0: Unit, may be null when taking them off <OBJECT>
 * 1: Key of the unit <STRING>
 * 2: Look, [] for none <ARRAY>
 */
params ["_unit", "_key", "_look"];

private _entry = katvis_main_stained get _key;
if (isNil "_entry") then {
    if (_look isEqualTo []) exitWith {};
    _entry = [createHashMap, [], 0, 0];
    katvis_main_stained set [_key, _entry];
};
if (isNil "_entry") exitWith {};
_entry params ["_selections"];

private _path = {format ["#(rgb,1024,1024,8)uiEx(display:%2,uniqueName:%1,texType:co)", _this, katvis_main_stainDisplay]};
private _release = {
    private _slot = katvis_main_stainSlots get _this;
    _slot set [0, ((_slot select 0) - 1) max 0];
};

// Another uniform, or a script has set a texture. That is the original from now on
private _current = getObjectTextures _unit;
private _changed = false;
{
    (_selections get _x) params ["", "_name"];
    if (toLowerANSI (_current param [_x, ""]) != toLowerANSI (_name call _path)) then {
        _name call _release;
        _selections deleteAt _x;
        _changed = true;
    };
} forEach (keys _selections);

if (_look isEqualTo []) exitWith {
    {
        _y params ["_original", "_name"];
        _unit setObjectTexture [_x, _original];
        _name call _release;
    } forEach _selections;
    katvis_main_stained deleteAt _key;
};
private _now = diag_tickTime;
_changed = _changed || {_look isNotEqualTo (_entry select 1)};
if (!_changed && {_now < _entry select 3}) exitWith {};
if (_changed) then {_entry set [2, _now]};
_entry set [1, _look];
// Often at first, while textures are still loading
_entry set [3, _now + ([5, 0.4] select (_now < (_entry select 2) + 4))];

private _model = toLowerANSI ((getModelInfo _unit) param [1, ""]);
private _known = _model in katvis_main_stainModels;
private _names = getArray (configFile >> "CfgVehicles" >> getText (configFile >> "CfgWeapons" >> uniform _unit >> "ItemInfo" >> "uniformClass") >> "hiddenSelections");
{
    private _index = _forEachIndex;
    (_selections getOrDefault [_index, [_x, ""]]) params ["_original", "_oldName"];
    if (_original == "" || {toLowerANSI (_names param [_index, ""]) in ["insignia", "clan", "clan_sign", "ribbon", "nametag", "badge", "id"]}) then {continue};
    private _lower = toLowerANSI _original;
    if (_lower select [0, 1] == "#" && {!(")color(" in _lower)}) then {continue};

    // Width: 0 while the game still loads it, -1 when it does not exist. Mean colour with the opacity
    (getTextureInfo _original) params [["_width", -1], "", ["_color", [0, 0, 0, 0]]];
    if (_width == 0) then {_entry set [3, _now + 0.4]};
    if (_width < 1 || {_color select 3 < 0.99}) then {continue};
    private _brightness = 0.3 * (_color select 0) + 0.6 * (_color select 1) + 0.1 * (_color select 2);

    // Only what is drawn, so that as many as possible share it: the parts for light wounds on a known layout,
    // otherwise just whether it is known
    private _drawn = +_look;
    private _onLayout = _known && {_index == 0};
    if (!_onLayout || {_look select 0 > 1}) then {_drawn set [4, []]};
    _drawn pushBack _onLayout;
    private _content = str [_lower, _drawn];

    private _slot = katvis_main_stainSlots getOrDefault [_oldName, []];
    if (_slot isEqualTo [] || {_slot select 1 != _content}) then {
        // The same texture on somebody else, then our own when nobody shares it, then an unused one, then a new one
        if (_oldName != "") then {_oldName call _release};
        private _newName = "";
        private _unused = "";
        {
            if (_y select 1 == _content) exitWith {_newName = _x};
            if (_y select 0 == 0 && {_unused == "" || {_x == _oldName}}) then {_unused = _x};
        } forEach katvis_main_stainSlots;
        if (_newName == "") then {
            _newName = _unused;
            if (_newName == "" && {count katvis_main_stainSlots < katvis_main_stainLimit}) then {
                _newName = format ["katvis_stain_%1", count katvis_main_stainSlots];
            };
            if (_newName != "") then {
                katvis_main_stainSlots set [_newName, [0, _content, _original, _drawn, _brightness, _now]];
            };
        };
        // Too many textures: the same uniform at the same step, or it stays clean
        if (_newName == "") then {
            {
                if (toLowerANSI (_y select 2) == _lower && {(_y select 3) select [0, 2] isEqualTo (_drawn select [0, 2])}) exitWith {_newName = _x};
            } forEach katvis_main_stainSlots;
        };
        if (_newName == "") then {
            if (_oldName != "") then {
                _unit setObjectTexture [_index, _original];
                _selections deleteAt _index;
            };
            continue;
        };
        _slot = katvis_main_stainSlots get _newName;
        _slot set [0, (_slot select 0) + 1];
        _selections set [_index, [_original, _newName]];
        // Drawn before it is seen, unless it is new: then its display draws it when the game creates it
        private _display = findDisplay _newName;
        if (!isNull _display && {_display getVariable ["katvis_main_key", ""] != _slot select 1}) then {
            [_display] call katvis_main_fnc_drawStains;
        };
        if (_newName != _oldName) then {_unit setObjectTexture [_index, _newName call _path]};
        continue;
    };

    // Unchanged. Now and then again, in case the graphics card has lost it
    if (_now > (_slot select 5) + 10 || {_now < (_entry select 2) + 4}) then {
        _slot set [5, _now];
        private _display = findDisplay _oldName;
        if (isNull _display) exitWith {};
        if (_display getVariable ["katvis_main_key", ""] != _slot select 1) then {
            [_display] call katvis_main_fnc_drawStains;
        } else {
            displayUpdate _display;
        };
    };
} forEach _current;
