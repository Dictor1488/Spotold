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
        private var renderedIcons:Dictionary = new Dictionary();
        private var icons:Array = ["missing", "detected", "undetected", ""];
        private var style:int = 1;
        private var offset:int = 0;
        private var align:int = 1;
        private var colorblind:Boolean = false;
        private var active:Boolean = true;
        private var _spotDisposing:Boolean = false;
        private var syncing:Boolean = false;
        private var layoutWarningLogged:Boolean = false;

        public function SpotPanel() {
            super();
            name = "inqSpotPanel";
        }

        private function member(o:*, key:String):* {
            try { return o ? o[key] : null; } catch (e:Error) { return null; }
        }

        private function getList():* {
            var panel:* = member(battlePage, "playersPanel");
            if (!panel) panel = member(battlePage, "epicRandomPlayersPanel");
            return member(panel, "listRight");
        }

        private function getHolder(list:*, id:int):* {
            if (!list) return null;
            var holder:* = null;
            try { holder = list.getHolderByVehicleID(id); } catch (e:Error) {}
            if (holder) return holder;
            try { return list.getHolderByVehicleId(id); } catch (e2:Error) {}
            return null;
        }

        private function getItem(list:*, id:int):DisplayObjectContainer {
            var holder:* = getHolder(list, id);
            if (!holder) return null;
            var item:* = null;
            try { item = holder.getListItem(); } catch (e:Error) {}
            if (!item) item = member(holder, "_listItem");
            if (!item) item = member(holder, "listItem");
            return item as DisplayObjectContainer;
        }

        private function ensure(id:int, container:DisplayObjectContainer):TextField {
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
            if (text.parent != container) {
                text.visible = false;
                if (text.parent) text.parent.removeChild(text);
                container.addChild(text);
            }
            return text;
        }

        private function hide(id:int):void {
            var text:TextField = rows[id] as TextField;
            if (text && text.visible) text.visible = false;
        }

        private function redraw(id:int, list:*):void {
            var index:int = int(states[id]);
            var icon:String = index >= 1 && index <= 4 ? String(icons[index-1]) : "";
            if (index == 3 && colorblind) icon = "colorblind";
            if (!active || index == 4 || icon == "") {
                hide(id);
                return;
            }

            var container:DisplayObjectContainer = getItem(list, id);
            var anchor:DisplayObject = member(container, "vehicleIcon") as DisplayObject;
            // Never use a text field or zero as a substitute anchor.
            if (!container || !anchor || !anchor.parent || !container.contains(anchor) ||
                !container.stage) {
                hide(id);
                if (container && !anchor && !layoutWarningLogged) {
                    layoutWarningLogged = true;
                    trace("[SpotPanel] vehicleIcon unavailable; waiting for row layout, vehicleID=" + id);
                }
                return;
            }

            // The native renderer can move its icon at any time. Match its current
            // row-local coordinates, including nested anchors.
            var px:Number = anchor.x;
            var py:Number = anchor.y;
            if (anchor.parent != container) {
                var point:Point = container.globalToLocal(anchor.parent.localToGlobal(new Point(px, py)));
                px = point.x;
                py = point.y;
            }
            if (!isFinite(px) || !isFinite(py)) {
                hide(id);
                return;
            }

            var text:TextField = ensure(id, container);
            var targetX:Number = Math.round(px + (align == 0 ? -109 : 22) + offset);
            var targetY:Number = Math.round(py);
            if (text.x != targetX) text.x = targetX;
            if (text.y != targetY) text.y = targetY;

            // Unlike layout synchronization, the bitmap changes only when the
            // actual spot state or style changes. Do not reload HTML each frame.
            var iconKey:String = style + ":" + icon;
            if (renderedIcons[id] !== iconKey) {
                text.htmlText = '<img src="img://gui/spottedstatus/styles/' + style + '/' + icon + '.png" width="' + (style == 2 ? 15 : 19) + '" height="' + (style == 2 ? 24 : 19) + '">';
                renderedIcons[id] = iconKey;
            }
            if (text.visible != container.visible) text.visible = container.visible;
        }

        private function safeRedraw(id:int, list:*):void {
            try {
                redraw(id, list);
            } catch (e:Error) {
                hide(id);
                if (!layoutWarningLogged) {
                    layoutWarningLogged = true;
                    trace("[SpotPanel] row layout: " + e.message + ", vehicleID=" + id);
                }
            }
        }

        private function refreshRows():void {
            if (_spotDisposing || !active) return;
            var list:* = getList();
            for (var key:* in states) safeRedraw(int(key), list);
        }

        private function startSync():void {
            if (_spotDisposing || !active || syncing) return;
            syncing = true;
            addEventListener(Event.ENTER_FRAME, onFrame);
        }

        private function stopSync():void {
            if (!syncing) return;
            syncing = false;
            removeEventListener(Event.ENTER_FRAME, onFrame);
        }

        private function onFrame(event:Event):void {
            // Independent SWF: cannot override the sealed stock row's draw()
            // like XVM without patching battle.swf. Instead track live row layout
            // in the display lifecycle, without depending on panel notifications.
            refreshRows();
        }

        public function as_setState(id:int, state:int):void {
            if (_spotDisposing || id <= 0) return;
            states[id] = state;
            if (active) {
                safeRedraw(id, getList());
                startSync();
            }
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
            if (!active) {
                stopSync();
                for (var key:* in rows) hide(int(key));
            } else {
                as_refreshAll();
            }
        }

        public function as_refreshAll():void {
            if (_spotDisposing || !active) return;
            refreshRows();
            startSync();
        }

        public function as_clear():void {
            stopSync();
            layoutWarningLogged = false;
            var oldRows:Dictionary = rows;
            rows = new Dictionary();
            states = new Dictionary();
            renderedIcons = new Dictionary();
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
