package com.dictor.spot.battle {
    import com.dictor.hpe.injector.BattleDisplayable;
    import flash.display.DisplayObject;
    import flash.display.DisplayObjectContainer;
    import flash.events.Event;
    import flash.geom.Point;
    import flash.text.TextField;
    import flash.utils.Dictionary;

    public class SpotPanel extends BattleDisplayable {
        private var states:Dictionary = new Dictionary();
        private var rows:Dictionary = new Dictionary();
        private var icons:Array = ["missing", "detected", "undetected", ""];
        private var style:int = 1;
        private var offset:int = 0;
        private var align:int = 1;
        private var colorblind:Boolean = false;
        private var active:Boolean = true;
        private var _spotDisposing:Boolean = false;
        private var observedPanel:DisplayObject;
        private var deferredFrames:int = 0;
        private var deferredRetries:int = 0;
        private var anchorWarningLogged:Boolean = false;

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
        private function getPanel():DisplayObject {
            var panel:* = member(battlePage, "playersPanel");
            if (!panel) panel = member(battlePage, "epicRandomPlayersPanel");
            return panel as DisplayObject;
        }
        private function observePanel():void {
            var panel:DisplayObject = getPanel();
            if (panel == observedPanel) return;
            unobservePanel();
            observedPanel = panel;
            if (!observedPanel) return;
            observedPanel.addEventListener("stateChanged", onPanelLayout, false, 0, true);
            observedPanel.addEventListener("onItemsCountChange", onPanelLayout, false, 0, true);
            observedPanel.addEventListener(Event.CHANGE, onPanelLayout, false, 0, true);
        }
        private function unobservePanel():void {
            if (!observedPanel) return;
            observedPanel.removeEventListener("stateChanged", onPanelLayout);
            observedPanel.removeEventListener("onItemsCountChange", onPanelLayout);
            observedPanel.removeEventListener(Event.CHANGE, onPanelLayout);
            observedPanel = null;
        }
        private function onPanelLayout(event:Event):void {
            queueRefresh();
        }
        private function queueRefresh():void {
            if (_spotDisposing || !active || deferredFrames > 0) return;
            // Coalesce layout notifications and let the stock renderer finish drawing.
            // This listener is temporary, never a continuous frame or timer loop.
            deferredFrames = 2;
            deferredRetries = 3;
            addEventListener(Event.ENTER_FRAME, onDeferredRefresh);
        }
        private function cancelRefresh():void {
            removeEventListener(Event.ENTER_FRAME, onDeferredRefresh);
            deferredFrames = 0;
            deferredRetries = 0;
        }
        private function onDeferredRefresh(event:Event):void {
            if (_spotDisposing || !active) {
                cancelRefresh();
                return;
            }
            if (--deferredFrames > 0) return;
            removeEventListener(Event.ENTER_FRAME, onDeferredRefresh);
            var complete:Boolean = refreshRows();
            // A holder/anchor may not yet exist during initial panel construction.
            // Retry only a bounded number of frames, then wait for another real event.
            if (!complete && deferredRetries > 0) {
                --deferredRetries;
                deferredFrames = 1;
                addEventListener(Event.ENTER_FRAME, onDeferredRefresh);
            } else {
                cancelRefresh();
            }
        }
        private function getItem(id:int):* {
            var panel:* = getPanel();
            if (!panel) return null;
            var holder:* = getHolder(member(panel, "listRight"), id);
            if (!holder) return null;
            var item:* = null;
            try { item = holder.getListItem(); } catch (e:Error) {}
            if (item) return item;
            item = member(holder, "_listItem");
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
                text.visible = false;
                rows[id] = text;
            }
            if (item is DisplayObjectContainer && text.parent != item) {
                if (text.parent) text.parent.removeChild(text);
                DisplayObjectContainer(item).addChild(text);
            }
            return text;
        }
        private function redraw(id:int):Boolean {
            var state:* = states[id];
            var text:TextField = rows[id] as TextField;
            var index:int = int(state);
            var icon:String = index >= 1 && index <= 4 ? String(icons[index-1]) : "";
            if (index == 3 && colorblind) icon = "colorblind";
            if (state == null || !active || index == 4 || icon == "") {
                if (text) text.visible = false;
                return true;
            }
            var container:DisplayObjectContainer = getItem(id) as DisplayObjectContainer;
            var anchor:DisplayObject = member(container, "vehicleIcon") as DisplayObject;
            // Never use vehicleTF or an arbitrary origin for an icon-based offset.
            if (!container || !anchor || !anchor.parent || !container.contains(anchor) ||
                !container.stage) {
                if (text) text.visible = false;
                if (container && !anchor && !anchorWarningLogged) {
                    anchorWarningLogged = true;
                    trace("[SpotPanel] vehicleIcon unavailable; marker hidden until layout is ready. vehicleID=" + id);
                }
                return false;
            }
            // Keep the existing offsets in row-local coordinates.
            var point:Point = new Point(anchor.x, anchor.y);
            if (anchor.parent != container) {
                point = container.globalToLocal(anchor.parent.localToGlobal(point));
            }
            if (!isFinite(point.x) || !isFinite(point.y)) {
                if (text) text.visible = false;
                return false;
            }
            text = ensure(id, container);
            text.x = Math.round(point.x + (align == 0 ? -109 : 22) + offset);
            text.y = Math.round(point.y);
            text.htmlText = '<img src="img://gui/spottedstatus/styles/' + style + '/' + icon + '.png" width="' + (style == 2 ? 15 : 19) + '" height="' + (style == 2 ? 24 : 19) + '">';
            text.visible = container.visible;
            return true;
        }
        public function as_setState(id:int, state:int):void {
            if (_spotDisposing || id <= 0) return;
            states[id] = state;
            observePanel();
            if (!redraw(id)) queueRefresh();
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
            if (!active) cancelRefresh();
            as_refreshAll();
        }
        private function refreshRows():Boolean {
            observePanel();
            var complete:Boolean = true;
            for (var key:* in states) {
                if (!redraw(int(key))) complete = false;
            }
            return complete;
        }
        public function as_refreshAll():void {
            if (_spotDisposing) return;
            refreshRows();
            queueRefresh();
        }
        public function as_clear():void {
            cancelRefresh();
            unobservePanel();
            anchorWarningLogged = false;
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
