package com.dictor.spot.battle {
    import com.dictor.hpe.injector.BattleDisplayable;
    import flash.display.DisplayObject;
    import flash.display.DisplayObjectContainer;
    import flash.events.Event;
    import flash.geom.Rectangle;
    import flash.text.TextField;
    import flash.utils.Dictionary;
    import net.wg.data.constants.generated.PLAYERS_PANEL_STATE;
    import net.wg.gui.battle.random.views.stats.components.playersPanel.events.PlayersPanelEvent;
    import net.wg.gui.battle.random.views.stats.components.playersPanel.events.PlayersPanelSwitchEvent;

    public class SpotPanel extends BattleDisplayable {
        private static const TEXT_FIELD_GUTTER:Number = 2;
        private static const COMPACT_GAP:Number = 2;
        private var states:Dictionary = new Dictionary();
        private var rows:Dictionary = new Dictionary();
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
            if (layoutFrames == 0) addEventListener(Event.ENTER_FRAME, onLayoutFrame);
            // Let the stock row apply its pending layout before reading its coordinates.
            layoutFrames = 2;
        }
        private function onLayoutFrame(event:Event):void {
            if (--layoutFrames != 0) return;
            removeEventListener(Event.ENTER_FRAME, onLayoutFrame);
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
        private function compactMarkerX(item:DisplayObjectContainer, icon:DisplayObject,
                                        imageWidth:int):Number {
            var panelState:int = int(member(observedPanel, "state"));
            var columnName:String;
            switch (panelState) {
                case PLAYERS_PANEL_STATE.MEDIUM:
                case PLAYERS_PANEL_STATE.MEDIUM_NO_BADGES:
                    columnName = "playerNameCutTF";
                    break;
                case PLAYERS_PANEL_STATE.SHORT:
                case PLAYERS_PANEL_STATE.SHORT_NO_BADGES:
                    columnName = "fragsTF";
                    break;
                default:
                    return NaN;
            }
            var column:TextField = member(item, columnName) as TextField;
            if (!column) return NaN;

            var iconBounds:Rectangle = icon.getBounds(item);
            // The inline image starts after the marker TextField's built-in gutter.
            // The stock text also starts after a gutter, leaving room before its first glyph.
            var firstX:Number = Math.ceil((iconBounds.isEmpty() ? icon.x : iconBounds.right) +
                                          COMPACT_GAP - TEXT_FIELD_GUTTER);
            var lastX:Number = Math.floor(column.x - COMPACT_GAP - imageWidth);
            return Math.min(lastX, Math.max(firstX, firstX + offset));
        }
        private function redraw(id:int, refreshPosition:Boolean):void {
            var index:int = int(states[id]);
            var icon:String = index >= 1 && index <= 4 ? String(icons[index-1]) : "";
            if (index == 3 && colorblind) icon = "colorblind";
            var text:TextField = rows[id] as TextField;
            if (!active || icon == "") {
                if (text) text.visible = false;
                return;
            }
            var item:DisplayObjectContainer = getItem(id) as DisplayObjectContainer;
            if (!item) {
                if (text) text.visible = false;
                return;
            }
            var imageWidth:int = style == 2 ? 15 : 19;
            if (refreshPosition || !text || text.parent != item) {
                text = ensure(id, item);
                var anchor:DisplayObject = member(item, "vehicleIcon") as DisplayObject;
                var compactX:Number = anchor && align == 1 ? compactMarkerX(item, anchor, imageWidth) : NaN;
                if (!anchor) anchor = member(item, "vehicleTF") as DisplayObject;
                text.x = isNaN(compactX)
                    ? Math.round(anchor ? anchor.x + (align == 0 ? -109 : 22) + offset : offset)
                    : compactX;
                text.y = Math.round(anchor ? anchor.y : 0);
            }
            text.htmlText = '<img src="img://gui/spottedstatus/styles/' + style + '/' + icon + '.png" width="' + imageWidth + '" height="' + (style == 2 ? 24 : 19) + '">';
            text.visible = Boolean(member(item, "visible"));
        }
        public function as_setState(id:int, state:int):void {
            if (_spotDisposing || id <= 0) return;
            states[id] = state;
            redraw(id, false);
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
