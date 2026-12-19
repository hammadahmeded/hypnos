package com.example.final_project

import android.os.Build
import android.service.quicksettings.Tile
import android.service.quicksettings.TileService
import androidx.annotation.RequiresApi

@RequiresApi(Build.VERSION_CODES.N)
class NightModeTileService : TileService() {

    override fun onStartListening() {
        super.onStartListening()
        syncTileState()
    }

    override fun onClick() {
        super.onClick()
        if (!DndController.hasDndPermission(this)) {
            return
        }
        if (NightModeStorage.isDndActive(this)) {
            DndController.disableBedtimeDnd(this)
        } else {
            DndController.enableBedtimeDnd(this)
        }
        syncTileState()
    }

    private fun syncTileState() {
        val tile = qsTile ?: return
        val active = NightModeStorage.isDndActive(this)
        tile.state = if (active) Tile.STATE_ACTIVE else Tile.STATE_INACTIVE
        tile.label = "Night Mode"
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            tile.subtitle = if (active) "DND active" else "Off"
        }
        tile.updateTile()
    }
}
