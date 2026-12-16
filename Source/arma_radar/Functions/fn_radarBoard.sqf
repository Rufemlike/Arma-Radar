/*
    Author: Arma Radar Team
    File: fn_radarBoard.sqf
    Description:
        3D Tactical Radar Board System (UI-on-Texture + Crosshair Raycast Interaction).
        Projects the full interactive AIRDEF_Radar_BoardDisplay directly onto in-game
        screens, TVs, map boards, and tables using Arma 3's native ui(...) procedural texture.

        Features:
        - Real-time 1024x1024 UI-on-Texture projection (RscMapControl, CRT rings, sweep, contacts, panels).
        - Direct 3D crosshair interaction: aim at the screen (cursor follows crosshair),
          LMB to select targets or press buttons, RMB for orders, scroll wheel to zoom.
        - Distance-culled & throttled displayUpdate (0% FPS impact beyond 15m).
        - Keeps [F] Enter Radar Terminal action as fullscreen fallback.
*/

params [["_board", objNull]];

// Never execute 3D runtime loops inside 3DEN mission editor
if (is3DEN) exitWith {};

// Register single board if provided
if (!isNull _board) then {
    if (!(_board isKindOf "CAManBase")) then {
        _board setVariable ["AIRDEF_isRadarBoard", true, true];

        if (hasInterface) then {
            // Assign local unique UI texture name for this board instance
            private _uniqueName = _board getVariable ["AIRDEF_boardUniqueName", ""];
            if (_uniqueName == "") then {
                private _uid = (missionNamespace getVariable ["AIRDEF_boardUidCounter", 0]) + 1;
                missionNamespace setVariable ["AIRDEF_boardUidCounter", _uid];
                _uniqueName = format ["AIRDEF_Board_%1", _uid];
                _board setVariable ["AIRDEF_boardUniqueName", _uniqueName];
            };

            _board setObjectTexture [0, format ["#(rgb,1024,1024,1)ui(AIRDEF_Radar_BoardDisplay,%1)", _uniqueName]];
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

// Helper: Interactive button map [IDC, ActionType, ActionParam]
if (isNil "AIRDEF_boardButtons") then {
    AIRDEF_boardButtons = [
        [78520, "FILTER", "ALL"],
        [78521, "FILTER", "FRIENDLY"],
        [78522, "FILTER", "HOSTILE"],
        [78523, "FILTER", "MISSILES"],
        [78524, "FILTER", "DATALINK"],
        [78540, "TOGGLE", "RINGS"],
        [78541, "TOGGLE", "SWEEP"],
        [78542, "TOGGLE", "VECTORS"],
        [78543, "CENTER_RADAR", 0],
        [78544, "TOGGLE", "EMISSION"],
        [78550, "ACTION", "VECTOR"],
        [78551, "ACTION", "INTERCEPT_AI"],
        [78552, "ACTION", "CAP_AI"],
        [78553, "ACTION", "RTB"],
        [78554, "ACTION", "CLEAR"]
    ];
};

// Attach mouse click & scroll wheel handlers on main game display (46) for 3D board interaction
if (isNil "AIRDEF_boardInputInit") then {
    AIRDEF_boardInputInit = true;
    [] spawn {
        waitUntil { !isNull (findDisplay 46) };
        private _mainDisp = findDisplay 46;

        _mainDisp displayAddEventHandler ["MouseButtonDown", {
            params ["_disp46", "_button", "_xPos", "_yPos", "_shift", "_ctrl", "_alt"];
            if (dialog || { !isNull (findDisplay 78500) }) exitWith { false };

            private _aimed = missionNamespace getVariable ["AIRDEF_aimedBoard", []];
            if (count _aimed != 4) exitWith { false };

            _aimed params ["_board", "_disp", "_uiX", "_uiY"];
            if (isNull _board || { isNull _disp }) exitWith { false };

            disableSerialization;
            private _map = _disp displayCtrl 78501;

            if (_button == 0) then {
                // 1. Check if crosshair is over any UI button
                private _hitBtn = false;
                {
                    _x params ["_idc", "_actType", "_actParam"];
                    private _ctrl = _disp displayCtrl _idc;
                    if (!isNull _ctrl) then {
                        (ctrlPosition _ctrl) params ["_bx", "_by", "_bw", "_bh"];
                        if (_uiX >= _bx && { _uiX <= (_bx + _bw) } && { _uiY >= _by } && { _uiY <= (_by + _bh) }) exitWith {
                            _hitBtn = true;
                            playSoundUI ["\A3\ui_f\data\sound\RscButton\soundClick.wss", 0.5, 1];
                            [_actType, _actParam, _disp] call AIRDEF_fnc_uiInteractions;
                            displayUpdate _disp;
                        };
                    };
                    if (_hitBtn) exitWith {};
                } forEach AIRDEF_boardButtons;

                if (_hitBtn) exitWith { false };

                // 2. Check if crosshair is over the radar map
                if (!isNull _map) then {
                    (ctrlPosition _map) params ["_mx", "_my", "_mw", "_mh"];
                    if (_uiX >= _mx && { _uiX <= (_mx + _mw) } && { _uiY >= _my } && { _uiY <= (_my + _mh) }) then {
                        private _worldPos = _map ctrlMapScreenToWorld [_uiX, _uiY];
                        ["MAP_CLICK_SELECT", [_worldPos, _uiX, _uiY], _disp] call AIRDEF_fnc_uiInteractions;
                        displayUpdate _disp;
                    };
                };
            };

            if (_button == 1 && { !isNull _map }) then {
                (ctrlPosition _map) params ["_mx", "_my", "_mw", "_mh"];
                if (_uiX >= _mx && { _uiX <= (_mx + _mw) } && { _uiY >= _my } && { _uiY <= (_my + _mh) }) then {
                    private _worldPos = _map ctrlMapScreenToWorld [_uiX, _uiY];
                    ["MAP_CLICK_COMMAND", [_worldPos, _uiX, _uiY], _disp] call AIRDEF_fnc_uiInteractions;
                    displayUpdate _disp;
                };
            };

            false
        }];

        _mainDisp displayAddEventHandler ["MouseZChanged", {
            params ["_disp46", "_scroll"];
            if (dialog || { !isNull (findDisplay 78500) }) exitWith { false };

            private _aimed = missionNamespace getVariable ["AIRDEF_aimedBoard", []];
            if (count _aimed != 4) exitWith { false };

            _aimed params ["_board", "_disp", "_uiX", "_uiY"];
            if (isNull _board || { isNull _disp }) exitWith { false };

            disableSerialization;
            private _map = _disp displayCtrl 78501;
            if (isNull _map) exitWith { false };

            (ctrlPosition _map) params ["_mx", "_my", "_mw", "_mh"];
            if (_uiX >= _mx && { _uiX <= (_mx + _mw) } && { _uiY >= _my } && { _uiY <= (_my + _mh) }) then {
                private _curScale = ctrlMapScale _map;
                private _factor = if (_scroll > 0) then { 0.80 } else { 1.25 };
                private _newScale = ((_curScale * _factor) max 0.01) min 1.0;
                private _focusPos = _map ctrlMapScreenToWorld [_uiX, _uiY];
                _map ctrlMapAnimAdd [0.06, _newScale, _focusPos];
                ctrlMapAnimCommit _map;
                displayUpdate _disp;
            };

            false
        }];
    };
};

// Start 3D Board Update & Crosshair Raycast Loop if not already active
if (isNil "AIRDEF_radarBoardDraw3D") then {
    AIRDEF_radarBoardLastScan = 0;
    AIRDEF_radarBoardDraw3D = addMissionEventHandler ["Draw3D", {
        if (is3DEN) exitWith {};
        disableSerialization;

        private _boards = missionNamespace getVariable ["AIRDEF_radarBoards", []];
        if (count _boards == 0) exitWith {
            missionNamespace setVariable ["AIRDEF_aimedBoard", []];
        };

        private _camObj = if (!isNull curatorCamera) then { curatorCamera } else { if (!isNull player) then { player } else { cameraOn } };
        if (isNull _camObj) exitWith {};
        private _camPosASL = getPosASL _camObj;

        private _anyNear = false;
        private _aimedResult = [];
        private _bestAimDist = 4.6;

        // Camera ray in world AGL for crosshair-to-screen intersection
        private _rayOriginAGL = positionCameraToWorld [0, 0, 0];
        private _rayTargetAGL = positionCameraToWorld [0, 0, 1];
        private _canAim = (!dialog && { isNull (findDisplay 78500) } && { isNull curatorCamera });

        {
            private _b = _x;
            if (!isNull _b && { alive _b } && { _b getVariable ["AIRDEF_isRadarBoard", false] }) then {
                private _dist = _camPosASL distance (getPosASL _b);
                if (_dist <= 15) then {
                    _anyNear = true;

                    // Ensure texture is applied locally (e.g. if board was registered on server or another client)
                    private _uniqueName = _b getVariable ["AIRDEF_boardUniqueName", ""];
                    if (_uniqueName == "") then {
                        private _uid = (missionNamespace getVariable ["AIRDEF_boardUidCounter", 0]) + 1;
                        missionNamespace setVariable ["AIRDEF_boardUidCounter", _uid];
                        _uniqueName = format ["AIRDEF_Board_%1", _uid];
                        _b setVariable ["AIRDEF_boardUniqueName", _uniqueName];
                        _b setObjectTexture [0, format ["#(rgb,1024,1024,1)ui(AIRDEF_Radar_BoardDisplay,%1)", _uniqueName]];
                        [_b] call AIRDEF_fnc_setupTerminal;
                    };

                    // Find the live UI-on-Texture Display handle
                    private _disp = displayNull;
                    {
                        if ((displayUniqueName _x) isEqualTo _uniqueName) exitWith { _disp = _x; };
                    } forEach allDisplays;

                    if (!isNull _disp) then {
                        // One-time initialization of the board's RscMapControl
                        if !(_disp getVariable ["AIRDEF_boardInited", false]) then {
                            _disp setVariable ["AIRDEF_boardInited", true];
                            private _map = _disp displayCtrl 78501;
                            if (!isNull _map) then {
                                _map ctrlAddEventHandler ["Draw", { _this call AIRDEF_fnc_radarDraw; }];

                                private _radars = missionNamespace getVariable ["AIRDEF_activeRadars", []];
                                private _centerPos = getPosASL _b;
                                private _radarRange = 25000;
                                if (count _radars > 0) then {
                                    (_radars select 0) params ["_rObj", "_rPos", "_rRng"];
                                    _centerPos = _rPos;
                                    _radarRange = _rRng max 5000;
                                };
                                private _wSize = if (isNil "worldSize" || { worldSize <= 0 }) then { 30000 } else { worldSize };
                                private _optScale = ((_radarRange * 2.3) / _wSize) max 0.12 min 0.95;
                                _map ctrlMapAnimAdd [0, _optScale, _centerPos];
                                ctrlMapAnimCommit _map;
                            };

                            private _curCtrl = _disp displayCtrl 78590;
                            if (!isNull _curCtrl) then { _curCtrl ctrlSetPosition [-1, -1, 0.030, 0.036]; _curCtrl ctrlCommit 0; };
                            private _hovCtrl = _disp displayCtrl 78591;
                            if (!isNull _hovCtrl) then { _hovCtrl ctrlSetPosition [-1, -1, 0, 0]; _hovCtrl ctrlCommit 0; };
                        };

                        // Crosshair ray-plane intersection when player is within 4.5m
                        private _isAimingThisBoard = false;
                        if (_canAim && { _dist <= 4.5 }) then {
                            private _bb = boundingBoxReal _b;
                            _bb params ["_bMin", "_bMax"];
                            _bMin params ["_minX", "_minY", "_minZ"];
                            _bMax params ["_maxX", "_maxY", "_maxZ"];

                            private _sizeX = abs (_maxX - _minX);
                            private _sizeY = abs (_maxY - _minY);
                            private _sizeZ = abs (_maxZ - _minZ);

                            private _isTable = false;
                            private _centerX = 0;
                            private _centerY = 0;
                            private _centerZ = 0;
                            private _halfW = 0.50;
                            private _halfH = 0.38;
                            private _pitchDeg = 0;

                            switch (true) do {
                                case (_b isKindOf "Land_MapBoard_F" || _b isKindOf "MapBoard_altis_F"): {
                                    _centerX = 0;
                                    _centerY = -0.015;
                                    _centerZ = 1.48;
                                    _halfW = 0.52;
                                    _halfH = 0.39;
                                    _pitchDeg = 8.5;
                                };
                                case (_b isKindOf "Land_TripodScreen_01_large_F" || _b isKindOf "TripodScreen_01_large_F"): {
                                    _centerX = 0;
                                    _centerY = _minY + 0.02;
                                    _centerZ = 1.55;
                                    _halfW = 1.06;
                                    _halfH = 0.59;
                                    _pitchDeg = 0;
                                };
                                case (_b isKindOf "Land_FlatTV_01_F" || _b isKindOf "FlatTV_01_F"): {
                                    _centerX = 0;
                                    _centerY = _minY;
                                    _centerZ = (_minZ + _maxZ) / 2;
                                    _halfW = 0.45;
                                    _halfH = 0.25;
                                    _pitchDeg = 0;
                                };
                                case (_b isKindOf "Land_CampingTable_F" || _b isKindOf "Land_TableDesk_F" || (_sizeZ < _sizeY && _sizeZ < _sizeX)): {
                                    _isTable = true;
                                    _centerX = (_minX + _maxX) / 2;
                                    _centerY = (_minY + _maxY) / 2;
                                    _centerZ = _maxZ;
                                    _halfW = (_sizeX * 0.46) min 1.1;
                                    _halfH = (_sizeY * 0.46) min 0.9;
                                    _pitchDeg = 0;
                                };
                                default {
                                    _centerX = (_minX + _maxX) / 2;
                                    _centerY = _minY;
                                    _centerZ = (_minZ + _maxZ) / 2;
                                    _halfW = (_sizeX * 0.46) min 1.1;
                                    _halfH = (_sizeZ * 0.46) min 0.9;
                                    _pitchDeg = 0;
                                };
                            };

                            private _oLocal = _b worldToModel _rayOriginAGL;
                            private _p1Local = _b worldToModel _rayTargetAGL;
                            private _dLocal = _p1Local vectorDiff _oLocal;

                            private _planeCenter = [_centerX, _centerY, _centerZ];
                            private _planeNormal = if (_isTable) then {
                                [0, 0, 1]
                            } else {
                                [0, -(cos _pitchDeg), sin _pitchDeg]
                            };

                            private _denom = _dLocal vectorDotProduct _planeNormal;
                            if (abs _denom > 0.0001) then {
                                private _t = ((_planeCenter vectorDiff _oLocal) vectorDotProduct _planeNormal) / _denom;
                                if (_t > 0.1 && { _t < _bestAimDist }) then {
                                    private _hit = _oLocal vectorAdd (_dLocal vectorMultiply _t);
                                    private _uLocal = (_hit select 0) - _centerX;
                                    private _vLocal = if (_isTable) then {
                                        (_hit select 1) - _centerY
                                    } else {
                                        ((_hit select 2) - _centerZ) * (cos _pitchDeg) + ((_hit select 1) - _centerY) * (sin _pitchDeg)
                                    };

                                    private _uiX = 0.5 + (_uLocal / (2 * _halfW));
                                    private _uiY = 0.5 - (_vLocal / (2 * _halfH));

                                    if (_uiX >= 0 && { _uiX <= 1 } && { _uiY >= 0 } && { _uiY <= 1 }) then {
                                        _bestAimDist = _t;
                                        _aimedResult = [_b, _disp, _uiX, _uiY];
                                        _isAimingThisBoard = true;

                                        private _curCtrl = _disp displayCtrl 78590;
                                        if (!isNull _curCtrl) then {
                                            _curCtrl ctrlSetPosition [_uiX - 0.015, _uiY - 0.018, 0.030, 0.036];
                                            _curCtrl ctrlCommit 0;
                                        };

                                        // Highlight hovered button if any
                                        private _hovCtrl = _disp displayCtrl 78591;
                                        if (!isNull _hovCtrl) then {
                                            private _hovered = false;
                                            {
                                                private _btn = _disp displayCtrl (_x select 0);
                                                if (!isNull _btn) then {
                                                    (ctrlPosition _btn) params ["_bx", "_by", "_bw", "_bh"];
                                                    if (_uiX >= _bx && { _uiX <= (_bx + _bw) } && { _uiY >= _by } && { _uiY <= (_by + _bh) }) exitWith {
                                                        _hovered = true;
                                                        _hovCtrl ctrlSetPosition [_bx, _by, _bw, _bh];
                                                        _hovCtrl ctrlCommit 0;
                                                    };
                                                };
                                                if (_hovered) exitWith {};
                                            } forEach AIRDEF_boardButtons;
                                            if (!_hovered) then {
                                                _hovCtrl ctrlSetPosition [-1, -1, 0, 0];
                                                _hovCtrl ctrlCommit 0;
                                            };
                                        };
                                    };
                                };
                            };
                        };

                        if (!_isAimingThisBoard) then {
                            private _curCtrl = _disp displayCtrl 78590;
                            if (!isNull _curCtrl) then { _curCtrl ctrlSetPosition [-1, -1, 0.030, 0.036]; _curCtrl ctrlCommit 0; };
                            private _hovCtrl = _disp displayCtrl 78591;
                            if (!isNull _hovCtrl) then { _hovCtrl ctrlSetPosition [-1, -1, 0, 0]; _hovCtrl ctrlCommit 0; };
                        };

                        // Throttled UI text & texture refresh
                        private _interval = if (_isAimingThisBoard || { _dist <= 6 }) then { 0.033 } else { 0.10 };
                        private _lastUpd = _disp getVariable ["AIRDEF_lastBoardUpd", 0];
                        if (diag_tickTime - _lastUpd >= _interval) then {
                            _disp setVariable ["AIRDEF_lastBoardUpd", diag_tickTime];

                            private _tracks = missionNamespace getVariable ["AIRDEF_trackCache", []];
                            private _radars = missionNamespace getVariable ["AIRDEF_activeRadars", []];

                            // Update header
                            private _ctrlTime = _disp displayCtrl 78503;
                            if (!isNull _ctrlTime) then {
                                private _hour = floor daytime;
                                private _min  = floor ((daytime - _hour) * 60);
                                private _sec  = floor ((((daytime - _hour) * 60) - _min) * 60);
                                private _timeStr = format ["%1:%2:%3",
                                    if (_hour < 10) then {"0" + str _hour} else {str _hour},
                                    if (_min < 10) then {"0" + str _min} else {str _min},
                                    if (_sec < 10) then {"0" + str _sec} else {str _sec}
                                ];
                                _ctrlTime ctrlSetText format ["СЕТЬ РЛС ПВО | TIME: %1 UTC | РЛС В СЕТИ: %2 | ТРЕКОВ: %3", _timeStr, count _radars, count _tracks];
                            };

                            // Update bottom status bar
                            private _ctrlStatus = _disp displayCtrl 78511;
                            if (!isNull _ctrlStatus) then {
                                private _allTracks  = count _tracks;
                                private _friendlies = { (_x select 8) == playerSide && !(_x select 9) } count _tracks;
                                private _hostiles   = { (_x select 8) != playerSide && !(_x select 9) && ((_x select 8) != civilian) } count _tracks;
                                private _missiles   = { (_x select 9) } count _tracks;
                                private _dataLink   = { (_x select 10) } count _tracks;

                                private _threatColor = if (_missiles > 0) then {"#FF2222"} else { if (_hostiles > 0) then {"#FFAA00"} else {"#00FF44"} };
                                private _threatText  = if (_missiles > 0) then {"ВНИМАНИЕ: ЗАСЕЧЕН ПУСК РАКЕТЫ!"} else { if (_hostiles > 0) then {"ВОЗДУШНАЯ ТРЕВОГА"} else {"НОРМА"} };

                                _ctrlStatus ctrlSetStructuredText parseText format [
                                    "<t color='%1' font='RobotoCondensed'>СТАТУС: [%2] | РЛС В СЕТИ: %3 | ВСЕГО: %4 | СОЮЗНЫХ: %5 | ВРАЖЕСКИХ: %6 | DATALINK: %7 | РАКЕТ: %8</t>",
                                    _threatColor, _threatText, count _radars, _allTracks, _friendlies, _hostiles, _dataLink, _missiles
                                ];
                            };

                            // Update emission button state
                            private _btnEm = _disp displayCtrl 78544;
                            if (!isNull _btnEm && { !isNil "AIRDEF_selectedRadar" } && { !isNull AIRDEF_selectedRadar }) then {
                                private _isOff = AIRDEF_selectedRadar getVariable ["AIRDEF_radarEmissionOff", false];
                                if (_isOff) then {
                                    _btnEm ctrlSetText "[!] ИЗЛУЧЕНИЕ: ВЫКЛ";
                                    _btnEm ctrlSetTextColor [1, 0.25, 0.2, 1];
                                } else {
                                    _btnEm ctrlSetText "[!] ИЗЛУЧЕНИЕ: ВКЛ";
                                    _btnEm ctrlSetTextColor [0.2, 1, 0.4, 1];
                                };
                            };

                            displayUpdate _disp;
                        };
                    };
                };
            };
        } forEach _boards;

        missionNamespace setVariable ["AIRDEF_aimedBoard", _aimedResult];

        // Keep radar target cache fresh when standing near any 3D board
        if (_anyNear && { isNull (findDisplay 78500) } && { time - AIRDEF_radarBoardLastScan >= 0.5 }) then {
            AIRDEF_radarBoardLastScan = time;
            [] call AIRDEF_fnc_scanTargets;
        };
    }];
};
