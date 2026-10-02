/*
    Author: Arma Radar Team
    File: fn_radarBoard.sqf
    Description:
        3D Tactical Radar Board System.
        Projects real-time circular radar display onto in-game boards, screens, and monitors
        (e.g. Land_MapBoard_F, MapBoard_altis_F, Land_MapBoard_01_Wall_Syndikat_Tanoa_F, Land_TripodScreen_01_large_F, Land_FlatTV_01_F, Land_NoticeBoard_F).
        
        Features:
        - Changes board surface to dark tactical CRT glass.
        - Renders range rings, rotating sweep beam, and contact blips directly on the board plane via Draw3D.
        - Dynamic model-to-world projection: 100% flush on any surface (vertical boards, tilted/leaning boards, horizontal tables).
        - Correctly accounts for easel/tripod legs and inclined/tilted whiteboard panels (pitch).
        - Distance-culled: draws only when player/camera is within 15m of the board (0% FPS impact outside).
        - Attaches action [F] Включить терминал РЛС to open full interactive screen.
*/

params [["_board", objNull]];

// Never execute 3D runtime drawing loops inside 3DEN mission editor
if (is3DEN) exitWith {};

// Register single board if provided
if (!isNull _board) then {
    if (!(_board isKindOf "CAManBase")) then {
        _board setVariable ["AIRDEF_isRadarBoard", true, true];
        
        // Dark tactical CRT display texture on board surface (index 0 is the screen/board face on all standard props)
        _board setObjectTexture [0, "#(argb,8,8,3)color(0.012,0.028,0.02,1)"];
        
        // Add terminal interaction action to board
        if (hasInterface) then {
            [_board] call AIRDEF_fnc_setupTerminal;
        };
        
        private _boards = missionNamespace getVariable ["AIRDEF_radarBoards", []];
        if !(_board in _boards) then {
            _boards pushBackUnique _board;
            missionNamespace setVariable ["AIRDEF_radarBoards", _boards, true];
        };
    };
};

if (!hasInterface) exitWith {};

// Start 3D Drawing loop if not already active
if (isNil "AIRDEF_radarBoardDraw3D") then {
    AIRDEF_radarBoardDraw3D = addMissionEventHandler ["Draw3D", {
        if (is3DEN) exitWith {};
        
        private _boards = missionNamespace getVariable ["AIRDEF_radarBoards", []];
        if (count _boards == 0) exitWith {};
        
        private _camObj = if (!isNull curatorCamera) then { curatorCamera } else { if (!isNull player) then { player } else { cameraOn } };
        if (isNull _camObj) exitWith {};
        private _camPos = getPosASL _camObj;
        
        private _userSide = playerSide;
        if (_userSide in [sideLogic, civilian, sideUnknown]) then {
            if (!isNull player && { (side (group player)) in [west, east, independent] }) then {
                _userSide = side (group player);
            } else {
                _userSide = west;
            };
        };
        
        // Find reference radar station (selected or primary)
        private _activeRadars = missionNamespace getVariable ["AIRDEF_activeRadars", []];
        private _refRadar = if (!isNil "AIRDEF_selectedRadar" && { !isNull AIRDEF_selectedRadar }) then {
            private _found = [];
            { if ((_x select 0) isEqualTo AIRDEF_selectedRadar) exitWith { _found = _x; }; } forEach _activeRadars;
            _found
        } else {
            if (count _activeRadars > 0) then { _activeRadars select 0 } else { [] };
        };
        
        if (count _refRadar == 0) exitWith {};
        _refRadar params [
            ["_rObj", objNull],
            ["_rPos", [0, 0, 0]],
            ["_rRange", 10000],
            ["_rName", "РЛС"],
            ["_phaseOffset", 0]
        ];
        if (_rRange <= 0) then { _rRange = 10000; };
        
        private _sweepSpeed = missionNamespace getVariable ["AIRDEF_sweepSpeed", 60];
        private _sweepAngle = ((time * _sweepSpeed) + _phaseOffset) % 360;
        
        private _isEmissionOff = if (!isNull _rObj) then { _rObj getVariable ["AIRDEF_radarEmissionOff", false] } else { false };

        {
            private _b = _x;
            if (!isNull _b && { alive _b } && { _b getVariable ["AIRDEF_isRadarBoard", false] } && { (_camPos distance (getPosASL _b)) <= 15 }) then {
                // Calculate 3D board plane geometry dynamically from bounding box in model coordinates
                private _bb = boundingBoxReal _b;
                _bb params ["_bMin", "_bMax"];
                _bMin params ["_minX", "_minY", "_minZ"];
                _bMax params ["_maxX", "_maxY", "_maxZ"];

                private _sizeX = abs (_maxX - _minX);
                private _sizeY = abs (_maxY - _minY);
                private _sizeZ = abs (_maxZ - _minZ);

                // Determine geometry and pitch based on object class and structure
                private _isTable = false;
                private _centerX = 0;
                private _centerY = 0;
                private _centerZ = 0;
                private _dispRadius = 0.40;
                private _pitchDeg = 0;

                switch (true) do {
                    // A. Tripod Whiteboards (tilted easel panel at top of legs, ~8.5 deg pitch)
                    case (_b isKindOf "Land_MapBoard_F" || _b isKindOf "MapBoard_altis_F"): {
                        _centerX = 0;
                        _centerY = -0.015;
                        _centerZ = 1.48;
                        _dispRadius = 0.39;
                        _pitchDeg = 8.5;
                    };
                    // B. Large Projection Screen on Tripod
                    case (_b isKindOf "Land_TripodScreen_01_large_F" || _b isKindOf "TripodScreen_01_large_F"): {
                        _centerX = 0;
                        _centerY = _minY;
                        _centerZ = 1.55;
                        _dispRadius = 0.58;
                        _pitchDeg = 0;
                    };
                    // C. Flat TV
                    case (_b isKindOf "Land_FlatTV_01_F" || _b isKindOf "FlatTV_01_F"): {
                        _centerX = 0;
                        _centerY = _minY;
                        _centerZ = (_minZ + _maxZ) / 2;
                        _dispRadius = 0.28;
                        _pitchDeg = 0;
                    };
                    // D. Horizontal Tables / Desks
                    case (_b isKindOf "Land_CampingTable_F" || _b isKindOf "Land_TableDesk_F" || (_sizeZ < _sizeY && _sizeZ < _sizeX)): {
                        _isTable = true;
                        _centerX = (_minX + _maxX) / 2;
                        _centerY = (_minY + _maxY) / 2;
                        _centerZ = _maxZ;
                        _dispRadius = ((_sizeX min _sizeY) * 0.44) min 0.85;
                        _pitchDeg = 0;
                    };
                    // E. Wall Boards (Land_MapBoard_01_Wall_..., Land_NoticeBoard_F, etc.)
                    default {
                        _centerX = (_minX + _maxX) / 2;
                        _centerY = _minY;
                        _centerZ = (_minZ + _maxZ) / 2;
                        _dispRadius = ((_sizeX min _sizeZ) * 0.44) min 0.85;
                        _pitchDeg = 0;
                    };
                };

                // Viewer position in board local coordinates
                private _pLocal = _b worldToModel _camPos;

                // Culling: don't render if camera is on the back/underside of the surface
                private _shouldDraw = true;
                if (_isTable) then {
                    if ((_pLocal select 2) < (_centerZ - 0.2)) then { _shouldDraw = false; };
                } else {
                    if ((_pLocal select 1) > (_centerY + 0.15)) then { _shouldDraw = false; };
                };

                if (_shouldDraw) then {
                    private _pitchRad = _pitchDeg * (pi / 180);
                    private _sinP = sin _pitchRad;
                    private _cosP = cos _pitchRad;
                    private _nOffset = 0.008; // 8 mm in front of board towards viewer

                    // Function to convert 2D radar plane coordinate [u, v] to 3D world coordinate
                    // Accounts for internal pitch (incline of whiteboard panel)
                    private _fnc_toWorld = if (_isTable) then {
                        {
                            params ["_u", "_v"];
                            _b modelToWorld [_centerX + _u, _centerY + _v, _centerZ + _nOffset]
                        }
                    } else {
                        {
                            params ["_u", "_v"];
                            private _lx = _centerX + _u;
                            private _ly = _centerY + (_v * _sinP) - (_nOffset * _cosP);
                            private _lz = _centerZ + (_v * _cosP) + (_nOffset * _sinP);
                            _b modelToWorld [_lx, _ly, _lz]
                        }
                    };

                    // Colors
                    private _ringColor1 = if (_isEmissionOff) then { [1, 0.55, 0.15, 0.80] } else { [0.05, 0.95, 0.35, 0.85] };
                    private _ringColor2 = if (_isEmissionOff) then { [0.8, 0.45, 0.12, 0.50] } else { [0.05, 0.75, 0.28, 0.55] };
                    private _ringColorSubtle = if (_isEmissionOff) then { [0.7, 0.38, 0.10, 0.30] } else { [0.05, 0.60, 0.22, 0.35] };
                    private _crossColor = if (_isEmissionOff) then { [0.8, 0.45, 0.12, 0.35] } else { [0.05, 0.65, 0.25, 0.40] };
                    private _topColor   = if (_isEmissionOff) then { [1, 0.6, 0.2, 0.95] }   else { [0.2, 1, 0.4, 0.95] };

                    // Scope center point in world space
                    private _centerPoint = [0, 0] call _fnc_toWorld;

                    // 1. Draw Range Rings (100%, 50%, 25%) with 24 segments (every 15 deg)
                    for "_a" from 0 to 345 step 15 do {
                        private _rad1 = _a * (pi / 180);
                        private _rad2 = (_a + 15) * (pi / 180);

                        private _s1 = sin _rad1;
                        private _c1 = cos _rad1;
                        private _s2 = sin _rad2;
                        private _c2 = cos _rad2;

                        // Outer 100% Ring
                        private _p1 = [_s1 * _dispRadius, _c1 * _dispRadius] call _fnc_toWorld;
                        private _p2 = [_s2 * _dispRadius, _c2 * _dispRadius] call _fnc_toWorld;
                        drawLine3D [_p1, _p2, _ringColor1];

                        // 50% Mid Ring
                        private _rHalf = _dispRadius * 0.5;
                        private _p1H = [_s1 * _rHalf, _c1 * _rHalf] call _fnc_toWorld;
                        private _p2H = [_s2 * _rHalf, _c2 * _rHalf] call _fnc_toWorld;
                        drawLine3D [_p1H, _p2H, _ringColor2];

                        // 25% Ring (subtle)
                        private _rQ = _dispRadius * 0.25;
                        private _p1Q = [_s1 * _rQ, _c1 * _rQ] call _fnc_toWorld;
                        private _p2Q = [_s2 * _rQ, _c2 * _rQ] call _fnc_toWorld;
                        drawLine3D [_p1Q, _p2Q, _ringColorSubtle];
                    };

                    // Crosshairs (West-East, South-North)
                    drawLine3D [
                        [-_dispRadius, 0] call _fnc_toWorld,
                        [_dispRadius, 0] call _fnc_toWorld,
                        _crossColor
                    ];
                    drawLine3D [
                        [0, -_dispRadius] call _fnc_toWorld,
                        [0, _dispRadius] call _fnc_toWorld,
                        _crossColor
                    ];

                    // Center Station Symbol (small cross)
                    private _cs = 0.015;
                    drawLine3D [[-_cs, 0] call _fnc_toWorld, [_cs, 0] call _fnc_toWorld, [0.3, 1, 0.45, 0.9]];
                    drawLine3D [[0, -_cs] call _fnc_toWorld, [0, _cs] call _fnc_toWorld, [0.3, 1, 0.45, 0.9]];

                    // 2. Rotating Radar Sweep Beam (active only when emission is ON)
                    if (!_isEmissionOff) then {
                        private _sweepRad = _sweepAngle * (pi / 180);
                        private _beamEnd = [(sin _sweepRad) * _dispRadius, (cos _sweepRad) * _dispRadius] call _fnc_toWorld;
                        drawLine3D [_centerPoint, _beamEnd, [0.35, 1, 0.5, 0.95]];

                        // CRT sweep afterglow trail
                        private _trailRad = (_sweepAngle - 7) * (pi / 180);
                        private _trailEnd = [(sin _trailRad) * _dispRadius, (cos _trailRad) * _dispRadius] call _fnc_toWorld;
                        drawLine3D [_centerPoint, _trailEnd, [0.1, 0.8, 0.3, 0.35]];
                    };

                    // Top Station Header Label (flush with the tilted board)
                    private _topPos = [0, _dispRadius + 0.035] call _fnc_toWorld;
                    private _topText = if (_isEmissionOff) then {
                        format ["[%1] • %2 КМ [РАДИОМОЛЧАНИЕ]", _rName, round (_rRange / 1000)]
                    } else {
                        format ["[%1] • %2 КМ", _rName, round (_rRange / 1000)]
                    };
                    drawIcon3D [
                        "#(argb,8,8,3)color(0,0,0,0)",
                        _topColor,
                        _topPos,
                        0, 0, 0,
                        _topText,
                        0,
                        0.022,
                        "RobotoCondensedBold",
                        "center"
                    ];

                    // Range Ring text marker (50% range)
                    private _rangeLabelPos = [0, _dispRadius * 0.5 + 0.02] call _fnc_toWorld;
                    drawIcon3D [
                        "#(argb,8,8,3)color(0,0,0,0)",
                        _ringColor2,
                        _rangeLabelPos,
                        0, 0, 0,
                        format ["%1км", round ((_rRange * 0.5) / 1000)],
                        0,
                        0.016,
                        "RobotoCondensed",
                        "center"
                    ];

                    // 3. Contacts & Aircraft
                    private _tracks = missionNamespace getVariable ["AIRDEF_trackCache", []];
                    if (_tracks isEqualType [] && { count _tracks > 0 }) then {
                        {
                            if (_x isEqualType [] && { count _x >= 9 }) then {
                                _x params ["_id", "_obj", "_tPos", "_timeSeen", "_speedKmh", "_altM", "_dir", "_name", "_side", ["_isMissile", false], ["_isDataLink", false]];
                                
                                private _plotData = if (!isNull _obj) then { _obj getVariable ["AIRDEF_plotData", []] } else { [] };
                                private _drawWorldPos = if (count _plotData > 0) then { _plotData select 0 } else { _tPos };
                                private _drawnSpeed = if (count _plotData > 0) then { _plotData select 2 } else { _speedKmh };
                                private _drawnAlt = if (count _plotData > 0) then { _plotData select 3 } else { _altM };
                                private _drawnDir = if (count _plotData > 0) then { _plotData select 1 } else { _dir };
                                
                                if (_drawWorldPos isEqualType [] && { count _drawWorldPos >= 2 }) then {
                                    private _dx = (_drawWorldPos select 0) - (_rPos select 0);
                                    private _dy = (_drawWorldPos select 1) - (_rPos select 1);
                                    private _dist = sqrt (_dx * _dx + _dy * _dy);
                                    
                                    if (_dist <= _rRange) then {
                                        private _u = (_dx / _rRange) * _dispRadius;
                                        private _v = (_dy / _rRange) * _dispRadius;
                                        private _tgt3D = [_u, _v] call _fnc_toWorld;
                                        
                                        private _isFriendly = (_side == _userSide || [_userSide, _side] call BIS_fnc_sideIsFriendly);
                                        
                                        private _icon = if (_isMissile) then {
                                            "\A3\ui_f\data\map\markers\nato\o_art.paa"
                                        } else {
                                            if (_isFriendly) then {
                                                if (!isNull _obj && { _obj isKindOf "Helicopter" }) then { "\A3\ui_f\data\map\markers\nato\b_air.paa" } else { "\A3\ui_f\data\map\markers\nato\b_plane.paa" }
                                            } else {
                                                "\A3\ui_f\data\map\markers\nato\o_plane.paa"
                                            }
                                        };
                                        
                                        private _color = if (_isMissile) then {
                                            [1, 0.2, 0.1, 0.95]
                                        } else {
                                            if (_isFriendly) then { [0.2, 1, 0.45, 0.95] } else { [1, 0.3, 0.2, 0.95] }
                                        };
                                        
                                        private _txt = if (_isMissile) then {
                                            format ["!КР! %1", _drawnSpeed]
                                        } else {
                                            format ["%1 [%2]", _name, _drawnAlt]
                                        };
                                        
                                        drawIcon3D [
                                            _icon,
                                            _color,
                                            _tgt3D,
                                            0.55, 0.55, _drawnDir,
                                            _txt,
                                            0,
                                            0.018,
                                            "RobotoCondensed",
                                            "right"
                                        ];
                                    };
                                };
                            };
                        } forEach _tracks;
                    };

                    // 4. Airports in Range
                    private _airports = missionNamespace getVariable ["AIRDEF_discoveredAirports", []];
                    if (_airports isEqualType [] && { count _airports > 0 }) then {
                        {
                            if (_x isEqualType [] && { count _x >= 3 }) then {
                                _x params ["_aptObj", "_aptPos", "_aptName", ["_aptType", "AIRPORT"]];
                                if (_aptPos isEqualType [] && { count _aptPos >= 2 }) then {
                                    private _adx = (_aptPos select 0) - (_rPos select 0);
                                    private _ady = (_aptPos select 1) - (_rPos select 1);
                                    private _aDist = sqrt (_adx * _adx + _ady * _ady);
                                    if (_aDist <= _rRange) then {
                                        private _au = (_adx / _rRange) * _dispRadius;
                                        private _av = (_ady / _rRange) * _dispRadius;
                                        private _apt3D = [_au, _av] call _fnc_toWorld;
                                        
                                        drawIcon3D [
                                            "\A3\ui_f\data\map\markers\nato\b_installation.paa",
                                            [0.35, 0.85, 1, 0.70],
                                            _apt3D,
                                            0.45, 0.45, 0,
                                            format ["[АЭР] %1", _aptName],
                                            0,
                                            0.015,
                                            "RobotoCondensed",
                                            "right"
                                        ];
                                    };
                                };
                            };
                        } forEach _airports;
                    };
                };
            };
        } forEach _boards;
    }];
};
