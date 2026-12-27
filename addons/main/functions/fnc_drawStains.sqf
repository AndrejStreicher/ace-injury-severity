/*
 * Draws a uniform with its stains onto a texture: the uniform's own texture, and on top of it the patterns of
 * blood that the game has for its uniforms (katvis_main_stainPatterns), more and darker layers for each step.
 *
 * Steps, the same on every uniform:
 *   1 light: a few small marks   2 severe: large stains   3 critical: stains everywhere, with dark clots or soot
 * The cloth always shows in between: colour on all of it looks dyed. Dried blood is brown, with red-brown patches.
 *
 * Nothing is known about the layout of a uniform's texture, so the marks are spread evenly over all of it. On
 * katvis_main_stainModels, light wounds are shown on the wounded body parts instead.
 *
 * Arguments:
 * 0: Display of the texture <DISPLAY>
 */
params ["_display"];

private _slot = katvis_main_stainSlots get displayUniqueName _display;
if (isNil "_slot") exitWith {}; // left over from another mission
_slot params ["", "_key", "_original", "_look", "_brightness"];
_look params ["_step", "_dry", "_kind", "_variation", "_parts", "_known"];

{ctrlDelete _x} forEach (allControls _display);
_display setVariable ["katvis_main_key", _key];

private _add = {
    params ["_texture", "_color", ["_area", [0, 0, 1, 1]], ["_angle", 0], ["_from", []]];
    if (_texture == "") exitWith {};
    if (_from isEqualTo []) exitWith {
        private _picture = _display ctrlCreate ["RscPicture", -1];
        _picture ctrlSetPosition _area;
        _picture ctrlSetText _texture;
        _picture ctrlSetTextColor _color;
        if (_angle != 0) then {_picture ctrlSetAngle [_angle, 0.5, 0.5]};
        _picture ctrlCommit 0;
    };
    // Only a part of the texture
    _area params ["", "", "_width", "_height"];
    _from params ["_x0", "_y0", "_w0", "_h0"];
    private _group = _display ctrlCreate ["RscControlsGroupNoScrollbars", -1];
    _group ctrlSetPosition _area;
    _group ctrlCommit 0;
    private _picture = _display ctrlCreate ["RscPicture", -1, _group];
    _picture ctrlSetPosition [-_x0 * _width / _w0, -_y0 * _height / _h0, _width / _w0, _height / _h0];
    _picture ctrlSetText _texture;
    _picture ctrlSetTextColor _color;
    _picture ctrlCommit 0;
};

// Brighter blood on dark cloth, where it would not be seen otherwise
private _light = linearConversion [0.12, 0.4, _brightness, 0, 1, true];
private _red = [1 - 0.28 * _light, 0.8 - 0.2 * _light, 0.75 - 0.15 * _light, 1];
private _soot = [0.03, 0.025, 0.02, 0.6];

private _stain = {
    params ["_pattern", ["_angle", 0], ["_area", [0, 0, 1, 1]], ["_from", []]];
    private _texture = katvis_main_stainPatterns select _pattern;
    if (_dry) exitWith {
        // Brown: darker cloth with a trace of red
        [_texture, [0, 0, 0, 0.6], _area, _angle, _from] call _add;
        [_texture, [0.8, 0.7, 0.7, 0.35 - 0.2 * (1 - _light)], _area, _angle, _from] call _add;
    };
    [_texture, _red, _area, _angle, _from] call _add;
    if (_light < 0.5) then {[_texture, _red, _area, _angle, _from] call _add};
};
private _burnt = {
    params ["_pattern", ["_angle", 0]];
    [katvis_main_stainPatterns select _pattern, _soot, [0, 0, 1, 1], _angle] call _add;
};

// Red-brown patches: the game's decals of light dirt, tinted. Blood patterns are too dark to turn brown on dark cloth
private _rustColor = [0.42, 0.23, 0.19, 0.85 - 0.15 * _light];
private _rust = {
    {
        _x params ["_x0", "_y0", "_size"];
        [katvis_main_stainRust, _rustColor, [_x0, _y0, _size, _size], _turn + 70 * _forEachIndex] call _add;
    } forEach _this;
};

[_original, [1, 1, 1, 1]] call _add;

private _turn = 90 * _variation;
if (_known && {_step == 1}) then {
    // Burns and explosions leave some soot
    if (_kind != "blood") then {[2, _turn] call _burnt};
    {
        _x params ["_part", "_level"];
        private _scale = [0.85, 1] select (_level > 1);
        {
            _x params ["_area", "_from"];
            _area params ["_ax", "_ay", "_aw", "_ah"];
            _area = [_ax + _aw * (1 - _scale) / 2, _ay + _ah * (1 - _scale) / 2, _aw * _scale, _ah * _scale];
            [0, 0, _area, _from] call _stain;
            if (_dry) then {
                _area params ["_ax", "_ay", "_aw", "_ah"];
                private _size = (_aw min _ah) * 0.6;
                [[_ax + (_aw - _size) / 2, _ay + (_ah - _size) / 2, _size]] call _rust;
            };
        } forEach (katvis_main_stainAreas select _part);
    } forEach _parts;
} else {
    private _burn = _kind == "burn";
    switch (_step) do {
        case 1: {
            // Three spatters of pattern 1, in a loose grid so that every side of the body gets some
            {
                _x params ["_x0", "_y0", "_size", "_from"];
                _from = [[0.56, 0.07, 0.24, 0.25], [0.32, 0.1, 0.2, 0.22], [0.05, 0.55, 0.3, 0.3]] select ((_from + _variation) % 3);
                [1, 0, [_x0, _y0, _size, _size * (_from select 3) / (_from select 2)], _from] call _stain;
            } forEach [
                [0.03, 0.05, 0.15, 0], [0.3, 0.12, 0.13, 1], [0.55, 0.02, 0.15, 0], [0.82, 0.12, 0.15, 1],
                [0.12, 0.36, 0.14, 1], [0.42, 0.4, 0.15, 0], [0.68, 0.33, 0.14, 0], [0.84, 0.45, 0.14, 1],
                [0.02, 0.7, 0.15, 0], [0.28, 0.66, 0.14, 1], [0.52, 0.72, 0.15, 0], [0.76, 0.7, 0.15, 1]
            ];
            if (_burn) then {[2, _turn] call _burnt};
        };
        case 2: {
            // Pattern 0 fits the known layout only as it is
            if (_kind != "blood") then {[1, _turn + 180] call _burnt};
            if (_burn) then {[3, _turn] call _burnt; [1, _turn + 90] call _burnt} else {
                [0, [_turn + 90, 0] select _known] call _stain;
                [1, _turn] call _stain;
            };
            [2, _turn + 180] call _stain;
        };
        default {
            _red = (_red select [0, 3]) vectorMultiply (0.75 - 0.13 * _light);
            _red set [3, 1];
            [1, _turn] call _stain;
            [1, _turn + 90] call _stain;
            [0, [_turn + 90, 0] select _known] call _stain;
            if (!_burn) then {
                [3, _turn + 180] call _stain;
            };
            [2, _turn] call _stain;
            if (_kind != "blood") then {
                [1, _turn + 180] call _burnt;
                [3, _turn + 90] call _burnt;
                if (_burn) then {[0, _turn + 180] call _burnt; [1, _turn + 270] call _burnt};
            };
            // Clots, or soot: small and nearly black, spread over the stains. Four decals, each time turned and
            // stretched differently, so that no shape repeats
            private _tint = [[0.6, 0.25, 0.23], [0.4, 0.36, 0.33]] select (_kind != "blood");
            for "_i" from 0 to 47 do {
                private _n = _i + 48 * _variation;
                private _width = 0.08 + 0.07 * ((_n * 0.618) % 1);
                private _height = _width * (0.65 + 0.7 * ((_n * 0.414) % 1));
                private _x0 = ((_n * 0.7549) % 1) * (1 - _width);
                private _y0 = ((_n * 0.5698) % 1) * (1 - _height);
                [katvis_main_stainClots select (_i % 4), _tint + [0.85 + 0.15 * ((_n * 0.732) % 1)], [_x0, _y0, _width, _height], (_n * 137) % 360] call _add;
            };
        };
    };
};

if (_dry && {!_known || {_step > 1}}) then {
    private _size = [0.09, 0.17, 0.24] select (_step - 1);
    ([
        [0.13, 0.4], [0.32, 0.5], [0.5, 0.4], [0.68, 0.5], [0.87, 0.42], [0.14, 0.12], [0.38, 0.16], [0.62, 0.1],
        [0.86, 0.14], [0.14, 0.82], [0.4, 0.76], [0.62, 0.86], [0.86, 0.78]
    ] apply {[(_x select 0) - _size / 2, (_x select 1) - _size / 2, _size]}) call _rust;
};

displayUpdate _display;
// Again while the game loads the textures, which it only starts now
{[{displayUpdate findDisplay _this}, displayUniqueName _display, _x] call CBA_fnc_waitAndExecute} forEach [0.3, 1, 2.5];
