// UI-on-Texture Display for 3D Tactical Radar Boards (#(rgb,1024,1024,1)ui(...))
// Uses normalized [0..1, 0..1] canvas coordinates (no safezoneX/W/H) for crisp 1:1 texture projection.
class AIRDEF_Radar_BoardDisplay
{
    idd = -1;
    movingEnable = 0;
    enableSimulation = 1;
    onLoad = "uiNamespace setVariable ['AIRDEF_lastBoardDisp', _this select 0];";

    class ControlsBackground
    {
        class ScreenBackground: AIRDEF_RscText
        {
            idc = -1;
            x = 0;
            y = 0;
            w = 1;
            h = 1;
            colorBackground[] = COLOR_CRT_BG;
        };

        class HeaderBar: AIRDEF_RscText
        {
            idc = -1;
            x = 0;
            y = 0;
            w = 1;
            h = 0.050;
            colorBackground[] = COLOR_CRT_PANEL_BG;
        };

        class LeftPanel: AIRDEF_RscText
        {
            idc = -1;
            x = 0;
            y = 0.050;
            w = 0.195;
            h = 0.895;
            colorBackground[] = COLOR_CRT_PANEL_BG;
        };

        class RightPanel: AIRDEF_RscText
        {
            idc = -1;
            x = 0.775;
            y = 0.050;
            w = 0.225;
            h = 0.895;
            colorBackground[] = COLOR_CRT_PANEL_BG;
        };

        class BottomBar: AIRDEF_RscText
        {
            idc = -1;
            x = 0;
            y = 0.945;
            w = 1;
            h = 0.055;
            colorBackground[] = COLOR_CRT_PANEL_BG;
        };
    };

    class Controls
    {
        // ================= HEADER =================
        class SystemTime: AIRDEF_RscText
        {
            idc = 78503;
            x = 0.012;
            y = 0.006;
            w = 0.720;
            h = 0.038;
            font = "PuristaBold";
            sizeEx = 0.025;
            colorText[] = COLOR_CRT_GREEN_BRIGHT;
            text = "СЕТЬ РЛС ПВО | TIME: 00:00:00 UTC | РЛС В СЕТИ: 0 | ТРЕКОВ: 0";
        };

        class BoardHint: AIRDEF_RscText
        {
            idc = 78592;
            style = 1; // ST_RIGHT
            x = 0.620;
            y = 0.008;
            w = 0.368;
            h = 0.034;
            font = "PuristaMedium";
            sizeEx = 0.019;
            colorText[] = {0.45, 1, 0.65, 0.85};
            text = "ПРИЦЕЛ — КУРСОР | ЛКМ — КЛИК | КОЛЕСО — ЗУМ";
        };

        // ================= CENTER MAP RADAR =================
        class RadarMap: AIRDEF_RscMapControl
        {
            idc = 78501;
            x = 0.195;
            y = 0.050;
            w = 0.580;
            h = 0.895;
        };

        // ================= LEFT TOOLBAR =================
        class FilterTitle: AIRDEF_RscText
        {
            idc = -1;
            x = 0.008;
            y = 0.060;
            w = 0.179;
            h = 0.028;
            font = "PuristaBold";
            sizeEx = 0.021;
            colorText[] = COLOR_CRT_GREEN_BRIGHT;
            text = "--- ФИЛЬТРЫ ЦЕЛЕЙ ---";
        };

        class BtnFilterAll: AIRDEF_RscButton
        {
            idc = 78520;
            x = 0.008;
            y = 0.095;
            w = 0.179;
            h = 0.036;
            sizeEx = 0.020;
            text = "[*] ВСЕ ЦЕЛИ";
        };

        class BtnFilterFriendly: AIRDEF_RscButton
        {
            idc = 78521;
            x = 0.008;
            y = 0.137;
            w = 0.179;
            h = 0.036;
            sizeEx = 0.020;
            text = "[+] СОЮЗНИКИ";
        };

        class BtnFilterHostile: AIRDEF_RscButton
        {
            idc = 78522;
            x = 0.008;
            y = 0.179;
            w = 0.179;
            h = 0.036;
            sizeEx = 0.020;
            text = "[!] ПРОТИВНИК";
        };

        class BtnFilterMissile: AIRDEF_RscButton
        {
            idc = 78523;
            x = 0.008;
            y = 0.221;
            w = 0.179;
            h = 0.036;
            sizeEx = 0.020;
            text = "[^] РАКЕТЫ";
        };

        class BtnFilterDatalink: AIRDEF_RscButton
        {
            idc = 78524;
            x = 0.008;
            y = 0.268;
            w = 0.179;
            h = 0.036;
            sizeEx = 0.020;
            text = "[~] DATALINK";
        };

        class OptTitle: AIRDEF_RscText
        {
            idc = -1;
            x = 0.008;
            y = 0.330;
            w = 0.179;
            h = 0.028;
            font = "PuristaBold";
            sizeEx = 0.021;
            colorText[] = COLOR_CRT_GREEN_BRIGHT;
            text = "--- СЛОИ ДИСПЛЕЯ ---";
        };

        class BtnToggleRings: AIRDEF_RscButton
        {
            idc = 78540;
            x = 0.008;
            y = 0.364;
            w = 0.179;
            h = 0.038;
            sizeEx = 0.020;
            text = "КОЛЬЦА: ВКЛ";
        };

        class BtnToggleSweep: AIRDEF_RscButton
        {
            idc = 78541;
            x = 0.008;
            y = 0.408;
            w = 0.179;
            h = 0.038;
            sizeEx = 0.020;
            text = "ЛУЧ РЛС: ВКЛ";
        };

        class BtnToggleVectors: AIRDEF_RscButton
        {
            idc = 78542;
            x = 0.008;
            y = 0.452;
            w = 0.179;
            h = 0.038;
            sizeEx = 0.020;
            text = "ВЕКТОРЫ: ВКЛ";
        };

        class BtnCenterRadar: AIRDEF_RscButton
        {
            idc = 78543;
            x = 0.008;
            y = 0.496;
            w = 0.179;
            h = 0.038;
            sizeEx = 0.019;
            text = "ЦЕНТРИРОВАТЬ РЛС";
        };

        class BtnToggleEmission: AIRDEF_RscButton
        {
            idc = 78544;
            x = 0.008;
            y = 0.544;
            w = 0.179;
            h = 0.040;
            sizeEx = 0.019;
            colorText[] = {0.2, 1, 0.4, 1};
            text = "[!] ИЗЛУЧЕНИЕ: ВКЛ";
        };

        // ================= RIGHT SIDEBAR =================
        class TargetHeader: AIRDEF_RscText
        {
            idc = -1;
            x = 0.783;
            y = 0.060;
            w = 0.209;
            h = 0.028;
            font = "PuristaBold";
            sizeEx = 0.021;
            colorText[] = COLOR_CRT_GREEN_BRIGHT;
            text = "--- ФОРМУЛЯР ЦЕЛИ ---";
        };

        class TargetInfoText: AIRDEF_RscStructuredText
        {
            idc = 78510;
            x = 0.783;
            y = 0.095;
            w = 0.209;
            h = 0.405;
            size = 0.020;
            colorBackground[] = {0.01, 0.04, 0.02, 0.6};
            text = "<t color='#00FF44' font='PuristaMedium'>НЕТ ВЫБРАННОЙ ЦЕЛИ.<br/><br/>Наведите прицел на отметку и нажмите ЛКМ для захвата.</t>";
        };

        class C2Header: AIRDEF_RscText
        {
            idc = -1;
            x = 0.783;
            y = 0.515;
            w = 0.209;
            h = 0.028;
            font = "PuristaBold";
            sizeEx = 0.021;
            colorText[] = COLOR_CRT_GREEN_BRIGHT;
            text = "--- УПРАВЛЕНИЕ (C2 / GCI) ---";
        };

        class BtnVectorIntercept: AIRDEF_RscButton
        {
            idc = 78550;
            x = 0.783;
            y = 0.550;
            w = 0.209;
            h = 0.038;
            sizeEx = 0.019;
            text = "[1] ВЕКТОРЕНИЕ (РАДИО)";
        };

        class BtnScramble: AIRDEF_RscButton
        {
            idc = 78551;
            x = 0.783;
            y = 0.594;
            w = 0.209;
            h = 0.038;
            sizeEx = 0.019;
            text = "[2] ПРИКАЗ: ПЕРЕХВАТ";
        };

        class BtnPatrolCAP: AIRDEF_RscButton
        {
            idc = 78552;
            x = 0.783;
            y = 0.638;
            w = 0.209;
            h = 0.038;
            sizeEx = 0.019;
            text = "[3] ПРИКАЗ: ПАТРУЛЬ (CAP)";
        };

        class BtnOrderRTB: AIRDEF_RscButton
        {
            idc = 78553;
            x = 0.783;
            y = 0.682;
            w = 0.209;
            h = 0.038;
            sizeEx = 0.019;
            text = "[4] ПРИКАЗ: НА БАЗУ (RTB)";
        };

        class BtnClearSelection: AIRDEF_RscButton
        {
            idc = 78554;
            x = 0.783;
            y = 0.726;
            w = 0.209;
            h = 0.038;
            sizeEx = 0.019;
            text = "СБРОС ВЫБОРА";
        };

        // ================= BOTTOM STATUS BAR =================
        class BottomStatusBar: AIRDEF_RscStructuredText
        {
            idc = 78511;
            x = 0.010;
            y = 0.952;
            w = 0.980;
            h = 0.040;
            size = 0.020;
            text = "<t color='#00FF44' font='PuristaMedium'>СТАТУС: [НОРМА] | РЛС В СЕТИ: 0 | ВСЕГО: 0 | СОЮЗНЫХ: 0 | ВРАЖЕСКИХ: 0 | DATALINK: 0 | РАКЕТ: 0</t>";
        };

        // ================= 3D CROSSHAIR CURSOR & HOVER HIGHLIGHT =================
        class HoverHighlight: AIRDEF_RscText
        {
            idc = 78591;
            x = -1;
            y = -1;
            w = 0;
            h = 0;
            colorBackground[] = {0.1, 1, 0.45, 0.22};
        };

        class BoardCursor: AIRDEF_RscText
        {
            idc = 78590;
            style = 2; // ST_CENTER
            x = -1;
            y = -1;
            w = 0.030;
            h = 0.036;
            font = "PuristaBold";
            sizeEx = 0.034;
            colorText[] = {0.95, 1, 0.95, 1};
            colorBackground[] = {0, 0, 0, 0};
            shadow = 2;
            text = "+";
        };
    };
};
