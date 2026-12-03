package com.dictor.hpe.injector
{
   import net.wg.gui.battle.components.BattleUIDisplayable;
   import net.wg.gui.battle.views.BaseBattlePage;

   public class BattleDisplayable extends BattleUIDisplayable
   {
      public var battlePage:BaseBattlePage;
      public var componentName:String;

      private var _registered:Boolean = false;
      private var _disposing:Boolean = false;

      public function BattleDisplayable()
      {
         super();
      }

      public function initBattle():void
      {
         try
         {
            if (this._disposing || !this.battlePage)
               return;

            if (!this.battlePage.contains(this))
               this.battlePage.addChildAt(this, Math.min(1, this.battlePage.numChildren));

            if (!this.battlePage.isFlashComponentRegisteredS(this.componentName))
            {
               this.battlePage.registerFlashComponent(this, this.componentName);
               this._registered = true;
            }
         }
         catch (e:Error)
         {
            trace("[HpE] BattleDisplayable.initBattle: " + e.message);
         }
      }

      public function finiBattle():void
      {
         if (this._disposing) return;
         var page:BaseBattlePage = this.battlePage;
         var registered:Boolean = this._registered;
         this._registered = false;
         try
         {
            if (registered && page && page.isFlashComponentRegisteredS(this.componentName))
               page.unregisterFlashComponentS(this.componentName);
         }
         catch (e:Error)
         {
            trace("[Spot] unregister error: " + e.message);
         }
         finally
         {
            this.detachFromPage();
         }
      }

      private function detachFromPage():void
      {
         try
         {
            if (this.parent)
               this.parent.removeChild(this);
         }
         catch (e:Error)
         {
            trace("[Spot] detach error: " + e.message);
         }
      }

      override protected function onDispose():void
      {
         if (this._disposing) return;
         this._disposing = true;
         // The framework already owns unregistration during disposal.
         // Unregistering here can recursively dispose the same component.
         this._registered = false;
         try
         {
            this.detachFromPage();
         }
         finally
         {
            this.battlePage = null;
            this.componentName = null;
            super.onDispose();
         }
      }
   }
}
