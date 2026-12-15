package com.dictor.spot.battle {
    import com.dictor.hpe.injector.BattleDisplayable;
    import flash.display.DisplayObject;
    import flash.display.DisplayObjectContainer;
    import flash.events.Event;
    import flash.geom.Point;
    import flash.text.TextField;
    import flash.text.TextLineMetrics;
    import flash.utils.Dictionary;
    import net.wg.gui.battle.random.views.stats.components.playersPanel.events.PlayersPanelEvent;
    import net.wg.gui.battle.random.views.stats.components.playersPanel.events.PlayersPanelSwitchEvent;

    public class SpotPanel extends BattleDisplayable {
        private var states:Dictionary = new Dictionary();
        private var rows:Dictionary = new Dictionary();
        private var renderedIcons:Dictionary = new Dictionary();
        private var observedPanel:DisplayObject;
        private var refreshFrames:int = 0;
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
            var holder:* = null;
            try { holder = list.getHolderByVehicleID(id); } catch (e:Error) {}
            if (holder) return holder;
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
            if (event.target == observedPanel) queueLayoutRefresh();
        }

        private function queueLayoutRefresh():void {
            if (_spotDisposing || !active) return;
            if (refreshFrames == 0) addEventListener(Event.ENTER_FRAME, onLayoutFrame);
            // Allow the stock renderers to redraw after the panel applies its mode.
            refreshFrames = 2;
        }

        private function onLayoutFrame(event:Event):void {
            if (--refreshFrames != 0) return;
            removeEventListener(Event.ENTER_FRAME, onLayoutFrame);
            as_refreshAll();
        }

        private function cancelLayoutRefresh():void {
            removeEventListener(Event.ENTER_FRAME, onLayoutFrame);
            refreshFrames = 0;
        }

        private function getList():* {
            var panel:DisplayObject = member(battlePage, "playersPanel") as DisplayObject;
            if (!panel) panel = member(battlePage, "epicRandomPlayersPanel") as DisplayObject;
            observePanel(active ? panel : null);
            return member(panel, "listRight");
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
        private function ensure(id:int, item:DisplayObjectContainer, vehicleText:DisplayObject):TextField {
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
            var vehicleIndex:int = item.getChildIndex(vehicleText);
            if (text.parent != item) {
                item.addChildAt(text, vehicleIndex + 1);
            } else {
                var currentIndex:int = item.getChildIndex(text);
                var targetIndex:int = currentIndex < vehicleIndex ? vehicleIndex : vehicleIndex + 1;
                if (currentIndex != targetIndex) item.setChildIndex(text, targetIndex);
            }
            return text;
        }

        private function keepClearOfNickname(item:DisplayObjectContainer, nameField:TextField,
                                             markerX:Number, iconWidth:int):Number {
            if (!nameField || !nameField.visible || !nameField.length || !item.contains(nameField))
                return markerX;
            var line:TextLineMetrics = nameField.getLineMetrics(0);
            var start:Point = item.globalToLocal(nameField.localToGlobal(new Point(line.x, 0)));
            var end:Point = item.globalToLocal(nameField.localToGlobal(new Point(line.x + line.width, 0)));
            var nameLeft:Number = Math.min(start.x, end.x);
            var nameRight:Number = Math.max(start.x, end.x);
            // Leave room for the bitmap and the TextField's two-pixel inset.
            var rightClearance:int = iconWidth + 4;
            if (markerX < nameRight && markerX + rightClearance > nameLeft)
                return Math.floor(nameLeft - rightClearance);
            return markerX;
        }

        private function redraw(id:int, list:*):Boolean {
            var index:int = int(states[id]);
            var icon:String = index >= 1 && index <= 4 ? String(icons[index-1]) : "";
            if (index == 3 && colorblind) icon = "colorblind";
            var text:TextField = rows[id] as TextField;
            if (!active || icon == "") {
                if (text) text.visible = false;
                return true;
            }
            var item:DisplayObjectContainer = getItem(list, id);
            var anchor:DisplayObject = member(item, "vehicleIcon") as DisplayObject;
            var vehicleText:DisplayObject = member(item, "vehicleTF") as DisplayObject;
            if (!item || !item.stage || !anchor || !anchor.parent || !item.contains(anchor) ||
                !vehicleText || vehicleText.parent != item) {
                if (text) {
                    text.visible = false;
                    if (text.parent && text.parent != item) text.parent.removeChild(text);
                }
                return false;
            }
            var position:Point = new Point(anchor.x, anchor.y);
            if (anchor.parent != item)
                position = item.globalToLocal(anchor.parent.localToGlobal(position));

            text = ensure(id, item, vehicleText);
            var iconWidth:int = style == 2 ? 15 : 19;
            var markerX:Number = Math.round(position.x + (align == 0 ? -109 : 22) + offset);
            markerX = keepClearOfNickname(item, member(item, "playerNameCutTF") as TextField, markerX, iconWidth);
            text.x = keepClearOfNickname(item, member(item, "playerNameFullTF") as TextField, markerX, iconWidth);
            text.y = Math.round(position.y);
            var iconKey:String = style + ":" + icon;
            if (renderedIcons[id] !== iconKey) {
                text.htmlText = '<img src="img://gui/spottedstatus/styles/' + style + '/' + icon + '.png" width="' + iconWidth + '" height="' + (style == 2 ? 24 : 19) + '">';
                renderedIcons[id] = iconKey;
            }
            text.visible = item.visible;
            return true;
        }
        public function as_setState(id:int, state:int):void {
            if (_spotDisposing || id <= 0) return;
            states[id] = state;
            if (!redraw(id, getList()) && refreshFrames == 0) queueLayoutRefresh();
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
            if (!active) cancelLayoutRefresh();
            as_refreshAll();
        }
        public function as_refreshAll():void {
            if (_spotDisposing) return;
            var list:* = getList();
            for (var key:* in states) redraw(int(key), list);
        }
        public function as_clear():void {
            cancelLayoutRefresh();
            observePanel(null);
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
