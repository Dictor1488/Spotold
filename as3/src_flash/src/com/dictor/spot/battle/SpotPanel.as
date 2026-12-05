package com.dictor.spot.battle {
    import com.dictor.hpe.injector.BattleDisplayable;
    import flash.display.DisplayObject;
    import flash.display.DisplayObjectContainer;
    import flash.events.TimerEvent;
    import flash.geom.Point;
    import flash.utils.Timer;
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
        private var layoutTimer:Timer = new Timer(250);
        private var renderedIcons:Dictionary = new Dictionary();

        public function SpotPanel() {
            super();
            name = "inqSpotPanel";
            layoutTimer.addEventListener(TimerEvent.TIMER, onLayoutTimer);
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
        private function getItem(id:int):* {
            var page:* = battlePage;
            var panel:* = member(page, "playersPanel");
            if (!panel) panel = member(page, "epicRandomPlayersPanel");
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
        private function redraw(id:int):void {
            var state:* = states[id];
            var item:* = getItem(id);
            var text:TextField = rows[id] as TextField;
            if (!(item is DisplayObjectContainer) || state == null || !active) {
                if (text) text.visible = false;
                return;
            }
            var index:int = int(state);
            var icon:String = index >= 1 && index <= 4 ? String(icons[index-1]) : "";
            if (index == 3 && colorblind) icon = "colorblind";
            if (index == 4 || icon == "") {
                if (text) text.visible = false;
                return;
            }
            var container:DisplayObjectContainer = item as DisplayObjectContainer;
            var anchor:DisplayObject = member(item, "vehicleIcon") as DisplayObject;
            // Offsets are calibrated against vehicleIcon, not vehicleTF.
            // During renderer rebuilds do not place the marker at a guessed origin.
            if (!anchor || !anchor.parent || !container.contains(anchor) ||
                !container.stage || !container.visible) {
                if (text) text.visible = false;
                return;
            }
            var point:Point = container.globalToLocal(anchor.parent.localToGlobal(new Point(anchor.x, anchor.y)));
            if (!isFinite(point.x) || !isFinite(point.y)) {
                if (text) text.visible = false;
                return;
            }
            text = ensure(id, container);
            var x:Number = Math.round(point.x + (align == 0 ? -109 : 22) + offset);
            var y:Number = Math.round(point.y);
            if (text.x != x) text.x = x;
            if (text.y != y) text.y = y;
            var iconKey:String = style + ":" + icon;
            if (renderedIcons[id] !== iconKey) {
                text.htmlText = '<img src="img://gui/spottedstatus/styles/' + style + '/' + icon + '.png" width="' + (style == 2 ? 15 : 19) + '" height="' + (style == 2 ? 24 : 19) + '">';
                renderedIcons[id] = iconKey;
            }
            if (!text.visible) text.visible = true;
        }
        private function onLayoutTimer(event:TimerEvent):void {
            as_refreshAll();
        }
        private function syncLayoutTimer():void {
            var hasStates:Boolean = false;
            for (var key:* in states) {
                hasStates = true;
                break;
            }
            if (!_spotDisposing && active && hasStates) {
                if (!layoutTimer.running) layoutTimer.start();
            } else {
                layoutTimer.stop();
            }
        }
        public function as_setState(id:int, state:int):void {
            if (_spotDisposing || id <= 0) return;
            states[id] = state;
            redraw(id);
            syncLayoutTimer();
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
            as_refreshAll();
            syncLayoutTimer();
        }
        public function as_refreshAll():void {
            if (_spotDisposing) return;
            for (var key:* in states) redraw(int(key));
        }
        public function as_clear():void {
            layoutTimer.stop();
            renderedIcons = new Dictionary();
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
            layoutTimer.stop();
            layoutTimer.removeEventListener(TimerEvent.TIMER, onLayoutTimer);
            try {
                as_clear();
            } finally {
                super.onDispose();
            }
        }
    }
}
