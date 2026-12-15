package com.dictor.spot.battle {
    import com.dictor.hpe.injector.BattleDisplayable;
    import flash.display.DisplayObject;
    import flash.display.DisplayObjectContainer;
    import flash.events.Event;
    import flash.geom.Point;
    import flash.text.TextField;
    import flash.utils.Dictionary;
    import net.wg.gui.battle.random.views.stats.components.playersPanel.events.PlayersPanelEvent;
    import net.wg.gui.battle.random.views.stats.components.playersPanel.events.PlayersPanelSwitchEvent;

    public class SpotPanel extends BattleDisplayable {
        private var states:Dictionary = new Dictionary();
        private var rows:Dictionary = new Dictionary();
        private var pendingDiagnostics:Dictionary = new Dictionary();
        private var observedPanel:DisplayObject;
        private var layoutFrames:int = 0;
        private var icons:Array = ["missing", "detected", "undetected", ""];
        private var style:int = 1;
        private var offset:int = 0;
        private var align:int = 1;
        private var colorblind:Boolean = false;
        private var active:Boolean = true;
        private var _spotDisposing:Boolean = false;

        public function SpotPanel() {
            super();
            name = "inqSpotPanel";
        }
        private function member(o:*, key:String):* {
            try { return o ? o[key] : null; } catch (e:Error) { return null; }
        }
        private function getHolder(list:*, id:int):* {
            if (!list) return null;
            try { return list.getHolderByVehicleID(id); } catch (e:Error) {}
            try { return list.getHolderByVehicleId(id); } catch (e2:Error) {}
            return null;
        }
        private function observePanel(panel:DisplayObject):void {
            if (panel == observedPanel) return;
            if (observedPanel) {
                observedPanel.removeEventListener(PlayersPanelSwitchEvent.STATE_REQUESTED, onPanelLayout);
                observedPanel.removeEventListener(PlayersPanelEvent.ON_ITEMS_COUNT_CHANGE, onPanelLayout);
            }
            observedPanel = panel;
            if (observedPanel) {
                observedPanel.addEventListener(PlayersPanelSwitchEvent.STATE_REQUESTED, onPanelLayout);
                observedPanel.addEventListener(PlayersPanelEvent.ON_ITEMS_COUNT_CHANGE, onPanelLayout);
            }
        }
        private function onPanelLayout(event:Event):void {
            if (_spotDisposing || !active || event.target != observedPanel) return;
            DebugUtils.LOG_WARNING("[INQ_SPOT_TRACE] panel_event " + event.type + " panelState=" + member(observedPanel, "state"));
            if (layoutFrames == 0) addEventListener(Event.ENTER_FRAME, onLayoutFrame);
            // Let the stock row apply its pending layout before reading its coordinates.
            layoutFrames = 2;
        }
        private function onLayoutFrame(event:Event):void {
            if (--layoutFrames != 0) return;
            removeEventListener(Event.ENTER_FRAME, onLayoutFrame);
            DebugUtils.LOG_WARNING("[INQ_SPOT_TRACE] layout_refresh panelState=" + member(observedPanel, "state"));
            as_refreshAll();
        }
        private function stopObservingLayout():void {
            observePanel(null);
            removeEventListener(Event.ENTER_FRAME, onLayoutFrame);
            layoutFrames = 0;
        }
        private function getItem(id:int):* {
            var page:* = battlePage;
            var panel:* = member(page, "playersPanel");
            if (!panel) panel = member(page, "epicRandomPlayersPanel");
            observePanel(panel as DisplayObject);
            if (!panel) return null;
            var holder:* = getHolder(member(panel, "listRight"), id);
            if (!holder) return null;
            try { return holder.getListItem(); } catch (e:Error) {}
            var item:* = member(holder, "_listItem");
            return item ? item : member(holder, "listItem");
        }
        private function ensure(id:int, item:*):TextField {
            var text:TextField = rows[id] as TextField;
            if (!text) {
                text = new TextField();
                text.name = "inqSpot_" + id;
                text.width = 24;
                text.height = 24;
                text.mouseEnabled = false;
                text.selectable = false;
                text.multiline = false;
                rows[id] = text;
            }
            if (item is DisplayObjectContainer && text.parent != item) {
                if (text.parent) text.parent.removeChild(text);
                DisplayObjectContainer(item).addChild(text);
            }
            return text;
        }
        private function markerSnapshot(text:TextField):String {
            if (!text) return "none";
            var globalPosition:Point = text.localToGlobal(new Point());
            return "parent=" + (text.parent ? text.parent.name : "none") +
                " local=" + text.x + "," + text.y + " global=" +
                globalPosition.x + "," + globalPosition.y + " visible=" + text.visible;
        }
        private function traceAfterState(event:Event):void {
            removeEventListener(Event.ENTER_FRAME, traceAfterState);
            for (var id:* in pendingDiagnostics) {
                var text:TextField = rows[id] as TextField;
                var anchor:DisplayObject = text ? member(text.parent, "vehicleIcon") as DisplayObject : null;
                DebugUtils.LOG_WARNING("[INQ_SPOT_TRACE] next_frame id=" + id +
                    " state=" + states[id] + " marker={" + markerSnapshot(text) + "}" +
                    " anchor=" + (anchor ? anchor.x + "," + anchor.y : "none"));
            }
            pendingDiagnostics = new Dictionary();
        }
        private function redraw(id:int, refreshPosition:Boolean):void {
            var index:int = int(states[id]);
            var icon:String = index >= 1 && index <= 4 ? String(icons[index-1]) : "";
            if (index == 3 && colorblind) icon = "colorblind";
            var text:TextField = rows[id] as TextField;
            var before:String = markerSnapshot(text);
            var origin:String = refreshPosition ? "refresh" : "state";
            if (!active || icon == "") {
                if (text) text.visible = false;
                DebugUtils.LOG_WARNING("[INQ_SPOT_TRACE] " + origin + " id=" + id +
                    " state=" + index + " result=hidden active=" + active + " before={" + before + "}");
                return;
            }
            var item:DisplayObjectContainer = getItem(id) as DisplayObjectContainer;
            if (!item) {
                if (text) text.visible = false;
                DebugUtils.LOG_WARNING("[INQ_SPOT_TRACE] " + origin + " id=" + id +
                    " state=" + index + " result=row_missing before={" + before + "}");
                return;
            }
            var sameRow:Boolean = text != null && text.parent == item;
            if (refreshPosition || !text || text.parent != item) {
                text = ensure(id, item);
                var anchor:DisplayObject = member(item, "vehicleIcon") as DisplayObject;
                if (!anchor) anchor = member(item, "vehicleTF") as DisplayObject;
                text.x = Math.round(anchor ? anchor.x + (align == 0 ? -109 : 22) + offset : offset);
                text.y = Math.round(anchor ? anchor.y : 0);
            }
            text.htmlText = '<img src="img://gui/spottedstatus/styles/' + style + '/' + icon + '.png" width="' + (style == 2 ? 15 : 19) + '" height="' + (style == 2 ? 24 : 19) + '">';
            text.visible = Boolean(member(item, "visible"));
            var liveIcon:DisplayObject = member(item, "vehicleIcon") as DisplayObject;
            var liveLabel:DisplayObject = member(item, "vehicleTF") as DisplayObject;
            DebugUtils.LOG_WARNING("[INQ_SPOT_TRACE] " + origin + " id=" + id +
                " state=" + index + " icon=" + icon + " sameRow=" + sameRow +
                " wroteXY=" + (refreshPosition || !sameRow) +
                " vehicleIcon=" + (liveIcon ? liveIcon.x + "," + liveIcon.y : "none") +
                " vehicleTF=" + (liveLabel ? liveLabel.x + "," + liveLabel.y : "none") +
                " before={" + before + "} after={" + markerSnapshot(text) + "}");
        }
        public function as_setState(id:int, state:int):void {
            if (_spotDisposing || id <= 0) return;
            DebugUtils.LOG_WARNING("[INQ_SPOT_TRACE] state_received id=" + id +
                " previous=" + states[id] + " next=" + state);
            states[id] = state;
            redraw(id, false);
            pendingDiagnostics[id] = true;
            addEventListener(Event.ENTER_FRAME, traceAfterState);
        }
        public function as_setSettings(styleValue:int, alignValue:int, xOffset:int, cb:Boolean):void {
            if (_spotDisposing) return;
            style = Math.max(0, Math.min(2, styleValue));
            align = alignValue == 0 ? 0 : 1;
            offset = Math.max(-150, Math.min(150, xOffset));
            colorblind = cb;
            as_refreshAll();
        }
        public function as_setVisibility(value:Boolean):void {
            if (_spotDisposing) return;
            active = value;
            if (!active) stopObservingLayout();
            as_refreshAll();
        }
        public function as_refreshAll():void {
            if (_spotDisposing) return;
            for (var key:* in states) redraw(int(key), true);
        }
        public function as_clear():void {
            stopObservingLayout();
            removeEventListener(Event.ENTER_FRAME, traceAfterState);
            pendingDiagnostics = new Dictionary();
            DebugUtils.LOG_WARNING("[INQ_SPOT_TRACE] clear");
            var oldRows:Dictionary = rows;
            rows = new Dictionary();
            states = new Dictionary();
            for each (var text:TextField in oldRows) {
                try {
                    if (text && text.parent) text.parent.removeChild(text);
                } catch (e:Error) {
                    trace("[SpotPanel] remove row: " + e.message);
                }
            }
        }
        override protected function onDispose():void {
            if (_spotDisposing) return;
            _spotDisposing = true;
            active = false;
            try {
                as_clear();
            } finally {
                super.onDispose();
            }
        }
    }
}
