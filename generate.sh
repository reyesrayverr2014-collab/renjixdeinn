#!/bin/bash
set -e
mkdir -p RENJIxDEINN/.
cat > RENJIxDEINN/README.md <<'__RENJI_EOF__'
# RENJIxDEINN (Crystal Optimizer) - Fabric client mod

Shows in Mod Menu as "RENJIxDEINN". Config: `config/renjixdeinn.json` (reloads automatically when saved).

- crystalSpeed (1.0 - 2.0): above 1.0 removes a crystal on your screen the moment you hit it.
- anchorSpeed (1.0 - 2.0): above 1.0 shows the anchor charge instantly when you place glowstone.
- totemFix (0 default, 1 better): removes the used totem from your hand locally on pop, so no ghost totem.

All effects are client-side prediction. The server still decides everything, and it corrects any mismatch.

Build (Minecraft 1.21.11, Java 21):
1. Install Gradle 9.2 or newer, then run `gradle wrapper` in this folder.
2. Run `./gradlew build` (Windows: `gradlew build`).
3. Put build/libs/renjixdeinn-1.0.0.jar in your mods folder with Fabric Loader 0.19.3 or newer and Fabric API.
__RENJI_EOF__
mkdir -p RENJIxDEINN/.
cat > RENJIxDEINN/build.gradle <<'__RENJI_EOF__'
plugins {
    id 'fabric-loom' version "${loom_version}"
    id 'maven-publish'
}

version = project.mod_version
group = project.maven_group
base { archivesName = project.archives_base_name }

repositories {}

dependencies {
    minecraft "com.mojang:minecraft:${project.minecraft_version}"
    mappings loom.officialMojangMappings()
    modImplementation "net.fabricmc:fabric-loader:${project.loader_version}"
    modImplementation "net.fabricmc.fabric-api:fabric-api:${project.fabric_version}"
}

processResources {
    inputs.property "version", project.version
    filesMatching("fabric.mod.json") { expand "version": project.version }
}

tasks.withType(JavaCompile).configureEach { options.release = 21 }

java {
    withSourcesJar()
    sourceCompatibility = JavaVersion.VERSION_21
    targetCompatibility = JavaVersion.VERSION_21
}
__RENJI_EOF__
mkdir -p RENJIxDEINN/.
cat > RENJIxDEINN/gradle.properties <<'__RENJI_EOF__'
org.gradle.jvmargs=-Xmx2G
minecraft_version=1.21.11
loader_version=0.19.3
loom_version=1.14-SNAPSHOT
fabric_version=0.141.3+1.21.11
mod_version=1.0.0
maven_group=dev.renjixdeinn
archives_base_name=renjixdeinn
__RENJI_EOF__
mkdir -p RENJIxDEINN/.
cat > RENJIxDEINN/settings.gradle <<'__RENJI_EOF__'
pluginManagement {
    repositories {
        maven { url = 'https://maven.fabricmc.net/' }
        mavenCentral()
        gradlePluginPortal()
    }
}
__RENJI_EOF__
mkdir -p RENJIxDEINN/src/main/java/dev/renjixdeinn
cat > RENJIxDEINN/src/main/java/dev/renjixdeinn/RenjiConfig.java <<'__RENJI_EOF__'
package dev.renjixdeinn;

import com.google.gson.Gson;
import com.google.gson.GsonBuilder;
import net.fabricmc.loader.api.FabricLoader;

import java.nio.file.Files;
import java.nio.file.Path;

public final class RenjiConfig {
    public String _help = "crystalSpeed / anchorSpeed: 1.0 = vanilla, above 1.0 = client-side prediction on (max 2.0). totemFix: 0 = default, 1 = better.";
    public float crystalSpeed = 1.5f;
    public float anchorSpeed = 1.5f;
    public int totemFix = 1;

    private static final Gson GSON = new GsonBuilder().setPrettyPrinting().create();
    private static final Path FILE = FabricLoader.getInstance().getConfigDir().resolve("renjixdeinn.json");
    private static RenjiConfig inst = new RenjiConfig();
    private static long stamp;

    public static RenjiConfig get() { return inst; }
    public boolean crystalOn() { return crystalSpeed > 1.0f; }
    public boolean anchorOn() { return anchorSpeed > 1.0f; }
    public boolean totemOn() { return totemFix > 0; }

    public static void load() {
        try {
            if (Files.exists(FILE)) {
                RenjiConfig c = GSON.fromJson(Files.readString(FILE), RenjiConfig.class);
                if (c != null) inst = c;
            }
        } catch (Exception e) {
            System.err.println("[RENJIxDEINN] Bad config, using defaults: " + e.getMessage());
            inst = new RenjiConfig();
        }
        inst.crystalSpeed = Math.max(1.0f, Math.min(2.0f, inst.crystalSpeed));
        inst.anchorSpeed = Math.max(1.0f, Math.min(2.0f, inst.anchorSpeed));
        inst.totemFix = Math.max(0, Math.min(1, inst.totemFix));
        try {
            Files.writeString(FILE, GSON.toJson(inst));
            stamp = Files.getLastModifiedTime(FILE).toMillis();
        } catch (Exception ignored) { }
    }

    public static void reloadIfChanged() {
        try {
            if (Files.exists(FILE) && Files.getLastModifiedTime(FILE).toMillis() != stamp) load();
        } catch (Exception ignored) { }
    }
}
__RENJI_EOF__
mkdir -p RENJIxDEINN/src/main/java/dev/renjixdeinn
cat > RENJIxDEINN/src/main/java/dev/renjixdeinn/RenjiDeinnMod.java <<'__RENJI_EOF__'
package dev.renjixdeinn;

import net.fabricmc.api.ClientModInitializer;
import net.fabricmc.fabric.api.client.event.lifecycle.v1.ClientTickEvents;

public class RenjiDeinnMod implements ClientModInitializer {
    public static final String ID = "renjixdeinn";
    private int ticks;

    @Override
    public void onInitializeClient() {
        RenjiConfig.load();
        ClientTickEvents.END_CLIENT_TICK.register(mc -> {
            if (++ticks % 40 == 0) RenjiConfig.reloadIfChanged();
        });
    }
}
__RENJI_EOF__
mkdir -p RENJIxDEINN/src/main/java/dev/renjixdeinn/mixin
cat > RENJIxDEINN/src/main/java/dev/renjixdeinn/mixin/GameModeMixin.java <<'__RENJI_EOF__'
package dev.renjixdeinn.mixin;

import dev.renjixdeinn.RenjiConfig;
import net.minecraft.client.Minecraft;
import net.minecraft.client.multiplayer.ClientLevel;
import net.minecraft.client.multiplayer.MultiPlayerGameMode;
import net.minecraft.client.player.LocalPlayer;
import net.minecraft.core.BlockPos;
import net.minecraft.world.InteractionHand;
import net.minecraft.world.InteractionResult;
import net.minecraft.world.entity.Entity;
import net.minecraft.world.entity.boss.enderdragon.EndCrystal;
import net.minecraft.world.entity.player.Player;
import net.minecraft.world.item.ItemStack;
import net.minecraft.world.item.Items;
import net.minecraft.world.level.block.Block;
import net.minecraft.world.level.block.Blocks;
import net.minecraft.world.level.block.RespawnAnchorBlock;
import net.minecraft.world.level.block.state.BlockState;
import net.minecraft.world.phys.BlockHitResult;
import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.injection.At;
import org.spongepowered.asm.mixin.injection.Inject;
import org.spongepowered.asm.mixin.injection.callback.CallbackInfo;
import org.spongepowered.asm.mixin.injection.callback.CallbackInfoReturnable;

@Mixin(MultiPlayerGameMode.class)
public class GameModeMixin {

    @Inject(method = "attack", at = @At("TAIL"))
    private void renji$crystalBreak(Player player, Entity target, CallbackInfo ci) {
        if (RenjiConfig.get().crystalOn() && target instanceof EndCrystal) {
            target.discard();
        }
    }

    @Inject(method = "useItemOn", at = @At("HEAD"))
    private void renji$anchorCharge(LocalPlayer player, InteractionHand hand, BlockHitResult hit,
                                    CallbackInfoReturnable<InteractionResult> cir) {
        if (!RenjiConfig.get().anchorOn()) return;
        ClientLevel level = Minecraft.getInstance().level;
        if (level == null) return;
        BlockPos pos = hit.getBlockPos();
        BlockState state = level.getBlockState(pos);
        if (!state.is(Blocks.RESPAWN_ANCHOR)) return;
        ItemStack held = player.getItemInHand(hand);
        int charge = state.getValue(RespawnAnchorBlock.CHARGE);
        if (held.is(Items.GLOWSTONE) && charge < 4) {
            level.setBlock(pos, state.setValue(RespawnAnchorBlock.CHARGE, charge + 1), Block.UPDATE_ALL);
            if (!player.getAbilities().instabuild) held.shrink(1);
        }
    }
}
__RENJI_EOF__
mkdir -p RENJIxDEINN/src/main/java/dev/renjixdeinn/mixin
cat > RENJIxDEINN/src/main/java/dev/renjixdeinn/mixin/PacketListenerMixin.java <<'__RENJI_EOF__'
package dev.renjixdeinn.mixin;

import dev.renjixdeinn.RenjiConfig;
import net.minecraft.client.Minecraft;
import net.minecraft.client.multiplayer.ClientPacketListener;
import net.minecraft.network.protocol.game.ClientboundEntityEventPacket;
import net.minecraft.world.InteractionHand;
import net.minecraft.world.item.ItemStack;
import net.minecraft.world.item.Items;
import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.injection.At;
import org.spongepowered.asm.mixin.injection.Inject;
import org.spongepowered.asm.mixin.injection.callback.CallbackInfo;

@Mixin(ClientPacketListener.class)
public class PacketListenerMixin {

    @Inject(method = "handleEntityEvent", at = @At("TAIL"))
    private void renji$antiGhostTotem(ClientboundEntityEventPacket packet, CallbackInfo ci) {
        if (!RenjiConfig.get().totemOn() || packet.getEventId() != 35) return;
        Minecraft mc = Minecraft.getInstance();
        if (mc.player == null || mc.level == null || packet.getEntity(mc.level) != mc.player) return;
        for (InteractionHand hand : InteractionHand.values()) {
            ItemStack stack = mc.player.getItemInHand(hand);
            if (stack.is(Items.TOTEM_OF_UNDYING)) {
                stack.shrink(1);
                break;
            }
        }
    }
}
__RENJI_EOF__
mkdir -p RENJIxDEINN/src/main/resources
cat > RENJIxDEINN/src/main/resources/fabric.mod.json <<'__RENJI_EOF__'
{
  "schemaVersion": 1,
  "id": "renjixdeinn",
  "version": "${version}",
  "name": "RENJIxDEINN",
  "description": "Crystal Optimizer: faster-feeling crystals, smoother respawn anchors, and an anti ghost totem fix. Configurable via config/renjixdeinn.json.",
  "authors": ["RENJI", "DEINN"],
  "license": "MIT",
  "environment": "client",
  "entrypoints": { "client": ["dev.renjixdeinn.RenjiDeinnMod"] },
  "mixins": ["renjixdeinn.mixins.json"],
  "depends": {
    "fabricloader": ">=0.19.3",
    "minecraft": "1.21.11",
    "java": ">=21",
    "fabric-api": "*"
  }
}
__RENJI_EOF__
mkdir -p RENJIxDEINN/src/main/resources
cat > RENJIxDEINN/src/main/resources/renjixdeinn.mixins.json <<'__RENJI_EOF__'
{
  "required": true,
  "minVersion": "0.8",
  "package": "dev.renjixdeinn.mixin",
  "compatibilityLevel": "JAVA_21",
  "client": ["GameModeMixin", "PacketListenerMixin"],
  "injectors": { "defaultRequire": 1 }
}
__RENJI_EOF__
