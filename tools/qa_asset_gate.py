"""Fail-closed QA checks for reviewed optional local art, not a texture waiver.

Only exact approved sensitive procedure bodies and asset strings are admitted
at their original paths. Whitespace, comments and unrelated procedures can
change. Update an approved object-sprite site only after reviewing its new
local file origin and proving the fallback and payload checks. Do not add new
terrain sites here: the existing terrain entries preserve the frozen build.

No local pack image, fingerprint value, or matched image path is written to the report.
A PE byte scan is a second guard, not a reverse-engineering claim about
arbitrarily encoded data; the asset-free compiler stage and source gate
constrain where image bytes can come from in the first place.
"""
from __future__ import annotations

from collections.abc import Iterable
from dataclasses import dataclass
import hashlib
from pathlib import Path
import re
import struct
import stat
import zlib

from release_provenance import _git
from source_layout import SourceLayoutError, odin_manifest_paths, read_odin_sources

PNG_SIGNATURE = b"\x89PNG\r\n\x1a\n"
MAX_EXECUTABLE_BYTES = 64 * 1024 * 1024
MAX_SHEET_BYTES = 16 * 1024 * 1024
MAX_SIGNATURES = 4096
BLOCKED_FILE_EXTENSIONS = frozenset({
    ".png", ".gif", ".bmp", ".jpg", ".jpeg", ".webp", ".tif", ".tiff", ".tga",
    ".dds", ".ico", ".svg", ".ase", ".aseprite", ".psd", ".kra",
    ".zip", ".7z", ".rar", ".pak", ".tar", ".gz",
})
_EMBED_DIRECTIVES = frozenset({"include", "incbin"})
_ALLOWED_KERNEL_IMPORTS = {
    "frame_native_timer.odin": "frame_wait_kernel32",
    "save_write_mutex.odin": "save_write_kernel32",
}
_ATLAS_HELPERS = frozenset({
    "Character_Atlas", "character_atlas_read", "character_atlas_open",
    "character_atlas_draw", "character_atlas_close",
})
_SIMPLE_IDENT = re.compile(r"[A-Za-z_][A-Za-z_0-9]*")
_BODY_TOKEN = re.compile(r"[A-Za-z_][A-Za-z_0-9]*|[^\s]")
_SAFE_ASSET_PATH = re.compile(r"assets/(?:[A-Za-z0-9_(). -]+/)+[A-Za-z0-9_(). -]+\.png")
_RESOURCE_EXACT = frozenset({
    "SetTextureFilter", "SetTextureWrap", "UnloadTexture", "ImageColorReplace",
    "UnloadImage", "UnloadRenderTexture", "EndTextureMode", "EndShaderMode", "SetShapesTexture", "UpdateSound",
    "DrawEllipse", "DrawEllipseLines",
})
_RESOURCE_PREFIX = (
    "Load", "DrawTexture", "UpdateTexture", "GenTexture", "GenImage",
    "SetShader", "BeginShader", "BeginTexture",
)

# Recorded from 042c08d and reviewed integrated 16282c3 (frozen pre-cutoff #65, optional bench #81, #62 QA overlay).
# Values are procedure token hashes and the exact per-module local PNG paths,
# not hashes or bytes of the licensed art.
REVIEWED_RUNTIME = {
    'src/cozy_farm/town_picnic_art.odin': (
        ((
            ('@atlas_type_declarations', '1'),
            ('town_picnic_assets_close', 'b91bc5ac6743f64d4ea0a5d55da4c372019cf8bf2653192b4ea6c0608b7bb3fd'),
            ('town_picnic_assets_open', '48b9139722e3ad3e27e1f7d2b137e433ebff49f3be4b8b5d774c0fe2ea041884'),
            ('town_picnic_badge', '53cc2e1ab5e09acc0406107a36554ded52b5152a0989aadf3decf508cb861c9b'),
        ), (
            'assets/Outdoor decoration/Picnic_Basket.png',
        ), ()),
    ),
    'src/cozy_farm/festival_bunting_art.odin': (
        ((
            ('@atlas_type_declarations', '1'),
            ('festival_bunting_assets_close', '0d13b58ed95549e04cbd4d110a42498b78b141af463a44e16818d8fa5595540d'),
            ('festival_bunting_assets_open', 'd3f61da58fdb25dcdd4733e67d2af2b2fe9c67fb54c4d7687f9a0f9346d06da6'),
            ('festival_bunting_sprite', '98043a3e8b2187a5ce22174305173c3ca3ff0f3e4a2b488963a190ff727e5ac1'),
        ), (
            'assets/Outdoor decoration/Outdoor_Decor_Animations/Other_Animations/Pole_and_Bunting_1_Anim.png',
        ), ()),
    ),
    # Reviewed optional Farm object sprite sites; do not admit terrain here.
    'src/cozy_farm/farm_structure_art.odin': (((('@atlas_type_declarations', '1'),
       ('farm_structure_assets_close', '4f110120b9d123acb8b13b1566cbf037b770e20fc66544c0819b2c509585c6a9'),
       ('farm_structure_assets_open', '90bf9a034e978c04241ef4976db01e5612c7f098e683e6e5eb9f38a2be2eb4f6'),
       ('farm_structure_draw', 'eb4744c10f22494cc43be1039e1982d4e83796a941ec846a8cc4ef38fac4758d')),
      ('assets/Animals/Bee/Bee_Hive.png',
       'assets/Buildings/Buildings/Houses/Wood/House_1_Wood_Base_Red.png',
       'assets/Buildings/Buildings/Unique_Buildings/Barn/Barn_Base_Blue.png',
       'assets/Buildings/Buildings/Unique_Buildings/Blacksmith_House/Blacksmith_House_Red.png',
       'assets/Buildings/Buildings/Unique_Buildings/Coop/Coop_Base_Red.png',
       'assets/Buildings/Buildings/Unique_Buildings/Shed/Shed_Green_Blue.png',
       'assets/Buildings/House_Decor/Anvil_Anim.png',
       'assets/Buildings/House_Decor/Chest_Anim.png',
       'assets/Buildings/House_Decor/Chimney_smoke_Anim.png'),
      ()),),
    'src/cozy_farm/farm_bee_sprite.odin': (
        ((
            ('@atlas_type_declarations', '1'),
            ('art_farm_bee_sprite', 'beeb50aa2cf679c6f12a97f7518bf857630b2825e415bdb101c0229e56b05511'),
            ('farm_bee_assets_close', '429c8032093c1a850b61514d6ea85e27af2dd59e74d9c0f372db373f8812f659'),
            ('farm_bee_assets_open', '675d1dc0a04591734e3d08a4adac5e3420f596bf7548ae7dab1661db87bfa397'),
        ), ('assets/Animals/Bee/Bee_Flying_Animation.png',), ()),
    ),
    'src/cozy_farm/farm_feed_trough.odin': (
        ((
            ('@atlas_type_declarations', '1'),
            ('farm_feed_trough_assets_close', '7c73911f9e46813123e369bcf173475b195f85d4fb26a5176eb665b2f5e31fd2'),
            ('farm_feed_trough_assets_open', 'b2000b4417d28fc3193f4011249d0ce41515b51b3bd9f0d3bc2ed5a27f9d8d2e'),
            ('farm_feed_trough_draw', 'bc3d06d7195de5436686eae58530832bd92660d2aa92b3c0d1ce833b95009a1d'),
        ), ('assets/Outdoor decoration/Water_Troughs.png',), ()),
    ),
    'src/cozy_farm/farm_care_hay.odin': (
        ((
            ('@atlas_type_declarations', '1'),
            ('farm_care_hay_assets_close', '1da5778be94af936397965e9b45d63b3969881691c7a52ee2d6b8c9d27c1798f'),
            ('farm_care_hay_assets_open', '5a4d0011f93893c6b2bf768f5c3f76236fe7ed93b9f792583fc619dd8a4537f0'),
            ('farm_care_hay_draw', 'e0473b54c53fb9acd72dba20d6972e902d442ee55db12febf7eaa4447cc5c418'),
        ), ('assets/Outdoor decoration/Hay_Bales.png',), ()),
    ),
    'src/cozy_farm/farm_chest_art.odin': (
        ((('farm_chest_open_sprite', '33f9d40983cc9fe222ccb8d8214ed4ffaafb56815df0663c54e6f7d4c52a22ee'),), (), ()),
    ),
    'src/cozy_farm/workshop_bake_receipt_art.odin': (
        ((
            ('@atlas_type_declarations', '1'),
            ('workshop_bake_assets_close', '6d9269da9d12afce107014ea8c558673588f8c4766922adb3b84e6422c5a0695'),
            ('workshop_bake_assets_open', 'e016e6740158201b7496b6b92be19efef5cde2428a5395a2bd5cd7ff478a30de'),
            ('workshop_bake_receipt_draw', '77896c17962f7b9fb2721e3e9b167f9b79300bfb57513115bf29219a84a9b354'),
        ), ('assets/Buildings/House_Decor/Furnace_Anim.png',), ()),
    ),
    'src/cozy_farm/farm_care_nest.odin': (
        ((
            ('@atlas_type_declarations', '1'),
            ('farm_care_nest_assets_close', '32f43c53e4c781051758b1f2625a0bbda92dfd0db19343a53a3b9fac683eacf1'),
            ('farm_care_nest_assets_open', '7deb664d14b950977f834dc2df7c734fc51fbe935750751b6b531ab106758bfc'),
            ('farm_care_nest_draw', 'cb987cb8086ae7829ad460dcc8ef46693369ea00c9072f6a9fd517c36773e6c2'),
        ), ('assets/Outdoor decoration/Nests.png',), ()),
    ),
    # End reviewed Farm object sprite sites.
    'src/cozy_farm/town_lantern_art.odin': (
        ((
            ('@atlas_type_declarations', '1'),
            ('town_lantern_assets_close', '8a69f79534b38249b34ed0987f6a5b826a865b2b9608b693616778c0941f1b4d'),
            ('town_lantern_assets_open', 'c1c9da9ec55375c03f780395193744a912a8b37d6ef3c21018b38227a0cbdc5a'),
            ('town_lantern_object', '2d38c9746d862e20b06f866e1c92651daec908de27d921cc51205a68fc4ec708'),
        ), (
            'assets/Outdoor decoration/Lantern.png',
        ), ('DrawTexturePro',)),
    ),
    'src/cozy_farm/town_sign_art.odin': (
        ((
            ('@atlas_type_declarations', '1'),
            ('town_bulletin_sprite', 'ca3e5f25afe0d84486d84e7fe751db00ff83860e88f03ff073dc41d129b7694f'),
            ('town_sign_assets_close', 'fa8d13c9ec1ad605ea066032f9355d8dddc8b1c2abea3c3b5bfadb812983e775'),
            ('town_sign_assets_open', '1ae232c1798484aed604bc927877dc2d348237a307f12d3ab0634132755d0aef'),
            ('town_waypost_wood_draw', '22ec48667ff8e1717193fec07d64a95f2ae69b8a29f39bc7aec0e30f056a96f9'),
        ), (
            'assets/Outdoor decoration/Signs.png',
        ), ('DrawTexturePro',)),
    ),
    'src/cozy_farm/town_planter_art.odin': (
        ((
            ('@atlas_type_declarations', '1'),
            ('town_planter_assets_close', 'fbad91708d6845bb6b5788f1bcf7509a5e0b04fd04fd5109834d81dd535a968e'),
            ('town_planter_assets_open', 'ac7b7b431eb3e53321121f44bc0335d6d946819d6eb39c54f5ce9bcf20ec4084'),
            ('town_planter_sprite', 'e4f458f7481820934492cc342e40781e1e4a36629bfacf09926601ea8e80b541'),
        ), (
            'assets/Buildings/House_Decor/Planters.png',
        ), ()),
    ),
    'src/cozy_farm/town_fountain_object.odin': (
        ((
            ('@atlas_type_declarations', '1'),
            ('town_fountain_object_assets_close', 'd09e7909126bcbf47cb19c6c0d538d7e6344f722991c119635aaccf6ef2ea812'),
            ('town_fountain_object_assets_open', 'e9a4c3b3c5ccd96fe3d184f9909d60a53379782230039ddf2c10a339380094ec'),
            ('town_fountain_sprite', '78a89a8fdc6e2aea8dbbf3639a684283cffffefbb7e40f450a972476e6b7e14e'),
        ), (
            'assets/Outdoor decoration/Outdoor_Decor_Animations/Other_Animations/Fountain_Anim.png',
        ), ()),
    ),
    'src/cozy_farm/town_prop_qa.odin': (
        ((
            ('test_town_prop_art', 'd204cfc9b9c4146f78e9690fde33542c769b6029f8d3e28d4e47df9b8628f56a'),
            ('town_prop_test_pixels', 'd8c4a46ff228c9cd0b6b82ddb19c53774506d52a40d6b9243844a4f5de9ed74e'),
        ), (
        ), ('BeginTextureMode', 'EndTextureMode', 'LoadImageFromTexture', 'LoadRenderTexture', 'UnloadImage', 'UnloadRenderTexture')),
    ),
    'src/cozy_farm/town_stall_art.odin': (
        ((
            ('@atlas_type_declarations', '1'),
            ('town_stall_assets_close', 'fea74fe95a9c7e3d5b747f72a5c9e58547c4942d68a5c7db4824275fe0c69382'),
            ('town_stall_assets_open', 'e14611b1672ee5de24f357277259f9f6184e5b1a0f417c6686f4857065283766'),
            ('town_stall_sprite', 'ebbffe0318a970e0d812303485af4ea32bb050f33114f4c5a5bb09ec9dd76bd9'),
        ), (
            'assets/Buildings/Buildings/Unique_Buildings/Stalls/Market_Stalls.png',
        ), ()),
    ),
    'src/cozy_farm/character_player.odin': (
        ((
            ('@atlas_type_declarations', '2'),
            ('player_character_assets_close', '1a14c8a8fdc0bb7c2a19d75ec76e93626c2309c540cebd3501bb06cb41b08643'),
            ('player_character_assets_open', 'af1f23d7559c468551aa63c38a9a27e2a753c3645fd5c8da6c21606198b76559'),
            ('player_character_draw', 'fab17c798a297155049a64284e1d33c4b640df0c6eaa79332b5a492061700315'),
        ), (
            'assets/Player/Chest/OG_Shirt/Shirt_1_Green.png',
            'assets/Player/Feet/Shoes_1_Brown.png',
            'assets/Player/Hands/Hands_1_Bare.png',
            'assets/Player/Head/Hair_1/Hair_1_Brown.png',
            'assets/Player/Legs/Farmer_Pants/Farmer_Pants_1_Blue.png',
            'assets/Player/Player_Base/Player_Base_animations.png',
        ), ()),
    ),
    'src/cozy_farm/character_player_test.odin': (
        ((
            ('test_player_character', 'fb985d8a7a197c303d4ab195d3e15099326d224ddc965ce38456c98fdd4f6e7f'),
        ), (
        ), ()),
    ),
    'src/cozy_farm/character_sprite.odin': (
        ((
            ('@atlas_type_declarations', '1'),
            ('character_atlas_close', '589e6b942c7fbe9f0c045d8cb14193810eed16ba515525482e4e7b65799feb53'),
            ('character_atlas_draw', 'fc73655246feb13842f6a6ed3326a84e5872f0af95141c656090d27147d0c532'),
            ('character_atlas_open', 'a768cb70d9b55641b3d2e9c815e8c6e1b91c61b7d23d55bc0e793ab56dc2946b'),
            ('character_atlas_read', 'fe3983c5b86e236ee22ff5b5e1170a1045d93ddb66475c724a1f069e1e96ef63'),
        ), (
        ), ('DrawTexturePro', 'ImageColorReplace', 'LoadImageFromMemory', 'LoadTextureFromImage', 'SetTextureFilter', 'UnloadImage', 'UnloadTexture')),
    ),
    'src/cozy_farm/farm_chicken_sprite.odin': (
        ((
            ('@atlas_type_declarations', '1'),
            ('art_farm_chicken_sprite', '0799b10cc36666285cefc82259a049443e58c137235ec4a4195c586ffeedfbb3'),
            ('farm_chicken_assets_close', '863ca5a42394d0935f3d46862f2ad24cecd1aba78b60417ecae5974d86596f68'),
            ('farm_chicken_assets_open', 'e534d828ec8873a4d4779f717db5b051e1528251d5a65cc29daf048f98effe9d'),
        ), (
            'assets/Animals/Chicken/Chicken_01.png',
        ), ()),
    ),
    'src/cozy_farm/farm_crop_sprite.odin': (
        ((
            ('@atlas_type_declarations', '1'),
            ('farm_crop_assets_close', 'ee0088f137816dde97c7146b6496914b24564c1cd0c495f7431c346da80fa1c5'),
            ('farm_crop_assets_open', 'f2cf44c1ae361ebee1e52861c29b132e36c26f854f50ac070f4d45c175e4fee7'),
            ('farm_crop_sprite_draw', 'bf40d3f84be2b0b2865e2d3af6fabee848d97e7052dbf1506a99e27fe13cf165'),
        ), (
            'assets/Crops/Crops.png',
            'assets/Crops/Crops_2.png',
        ), ()),
    ),
    'src/cozy_farm/farm_livestock_sprite.odin': (
        ((
            ('@atlas_type_declarations', '1'),
            ('art_farm_livestock_sprite', '5b8018a494d774439109f48bfa4a6440fd6c89313c70853eca3bb77e70d225e5'),
            ('farm_livestock_assets_close', '73000b0d9b24abdd9feff893d2a5b406afb54c525a8501e89f8713d4ea26b011'),
            ('farm_livestock_assets_open', 'de373355ae07d40f1785c2a47ad314277650f4e14294152b40937aed140a1d96'),
        ), (
            'assets/Animals/Cow/Cow_01.png',
            'assets/Animals/Duck/Duck_01.png',
            'assets/Animals/Sheep/Sheep_01.png',
        ), ()),
    ),
    'src/cozy_farm/farm_plot_soil.odin': (
        ((
            ('farm_plot_soil_draw', 'ce99c9df936c35fb90dda7ba884047ee96c47f7826f15877d2f6d84e5769ffc1'),
        ), (
        ), ('DrawTexturePro',)),
    ),
    'src/cozy_farm/item_icon_atlas.odin': (
        ((
            ('@atlas_type_declarations', '1'),
            ('item_icon_assets_close', '81fbd4580b18a3c9c657c2e04f9da06dd93a4540b176a85ef41772f0ff40d819'),
            ('item_icon_assets_open', '1a82b36d7d7ee40e24a7428cefffca9b26a5edf33212e15a6a3aff05fb3a52c0'),
            ('item_icon_draw', 'edb8d15f7109661ed4b6fabd27979fbd492a1604346700c8de237350e4dccaf7'),
        ), (
            'assets/Icons/Outline/Food_Icons_Outline.png',
        ), ()),
    ),
    'src/cozy_farm/native_dpi_probe.odin': (
        ((
            ('probe_native_dpi', '4dffcdbeb65bf73a389600c19fc4ac94dcf2719f392705fdd0fc986f461b5bb0'),
        ), (
        ), ('rlgl.DrawRenderBatchActive',)),
    ),
    'src/cozy_farm/npc_character_sprite.odin': (
        ((
            ('@atlas_type_declarations', '1'),
            ('npc_character_assets_close', '3840b53e1d57c721f4fdf78844b3a07d3c84479d3216fc528e661dd0012638b5'),
            ('npc_character_assets_open', 'ba555eb0b8acd59934a6bca94267a44612cc1b68390618c860ae18703d2d260a'),
            ('npc_character_draw', '907c143577e90213bafda47ce7d829d9b4da6457657818a385a5687e4771d5cd'),
        ), (
            'assets/NPCs (Premade)/Bartender_Katy.png',
            'assets/NPCs (Premade)/Chef_Chloe.png',
            'assets/NPCs (Premade)/Farmer_Bob.png',
            'assets/NPCs (Premade)/Farmer_Buba.png',
            'assets/NPCs (Premade)/Fisherman_Fin.png',
            'assets/NPCs (Premade)/Lumberjack_Jack.png',
            'assets/NPCs (Premade)/Miner_Mike.png',
        ), ()),
    ),
    'src/cozy_farm/npc_conversation_portrait.odin': (
        ((
            ('neighbor_portrait_draw', 'bcf7e56300288da5b6c6cf51125194df20bd941d533f5b39de7af111e0e15a43'),
        ), (
        ), ()),
    ),
    'src/cozy_farm/photo.odin': (
        ((
            ('frame_png', '0c52f66a9fa06d904fc4d2ed47ba0c675edc163b532f71a801ed7d6adf71d109'),
            ('save_player_photo', '63734d4cce5409c1637f0d098453f398119acc24f52f3554a79764272040901e'),
        ), (
        ), ('UnloadImage', 'rlgl.DrawRenderBatchActive')),
    ),
    'src/cozy_farm/scenery_tree_sprite.odin': (
        ((
            ('@atlas_type_declarations', '1'),
            ('scenery_tree_assets_close', '26be0dc6431968f99f9c2470bde0928c2431906b1b8ca0ef22c4e5f90239ef19'),
            ('scenery_tree_assets_open', '82f62c17f0d3dc4c116ede71f4df2d4d1e6f02bd1b5b508d0f7bb29c9e59b71c'),
            ('scenery_tree_sprite_draw', 'f5107fe85c5dd407decb9590fdb71923f64f1fc24e656588f7a7cde6de772c25'),
        ), (
            'assets/Trees/Big_Birch_Tree.png',
            'assets/Trees/Big_Fruit_Tree.png',
            'assets/Trees/Big_Oak_Tree.png',
            'assets/Trees/Big_Spruce_tree.png',
        ), ('DrawTexturePro',)),
    ),
    'src/cozy_farm/terrain_fountain_art.odin': (
        ((
            ('terrain_fountain_basin_draw', '2045432ed56ce326aee7029f0a16e27a983387bc72dfa9ab37865ecce44b1ca1'),
        ), (
        ), ('DrawTexturePro',)),
    ),
    'src/cozy_farm/terrain_gate_pavement.odin': (
        ((
            ('terrain_gate_pavement_draw', 'db87224f450b900f61594bbcd7ea6c49ae1c6e48f4ad493384e752ed8231d9b1'),
        ), (
        ), ('DrawTexturePro',)),
        ((
            ('terrain_pavement_draw', 'e8e6848b6882afa6b976077153091dbe75c07d8acd62ded4ea76751ea3a3c671'),
        ), (
        ), ('DrawTexturePro',)),
    ),
    'src/cozy_farm/terrain_ground_art.odin': (
        ((
            ('@atlas_type_declarations', '1'),
            ('terrain_ground_assets_close', '6b1ccf489c3c515fbcb382ed244c93a6c25c0362e5d2f7f27d53487f504ed479'),
            ('terrain_ground_assets_open', '0ad2fc01f78c0869a6ee471d280b00f01183b0531dc53747587da5680ac3fef8'),
            ('terrain_ground_grass_draw', 'c9ba152f9a8cba5c5e2d272e11c4ae4e9b3b36fcc208c402a37cfd0d1311fa26'),
            ('terrain_ground_path_draw', '286b75b4747e3877e3b1d324eaef3c0cb83a949126d78178a677a2a58ae0a48d'),
        ), (
            'assets/Tiles/Bridge/Bridge_Wood.png',
            'assets/Tiles/FarmLand/FarmLand_Tile.png',
            'assets/Tiles/Grass/Grass_1_Middle.png',
            'assets/Tiles/Grass/Grass_2_Middle.png',
            'assets/Tiles/Grass/Grass_3_Middle.png',
            'assets/Tiles/Grass/Grass_4_Middle.png',
            'assets/Tiles/Grass/Path_Middle.png',
            'assets/Tiles/Pavement_Tiles.png',
            'assets/Tiles/Water/Water_Middle_Anim_1.png',
            'assets/Tiles/Water/Water_Tile_1.png',
            'assets/Weather effects/Clouds.png',
            'assets/Weather effects/Wind_Anim.png',
        ), ('DrawTexturePro',)),
        ((
            ('@atlas_type_declarations', '1'),
            ('terrain_ground_assets_close', '6b1ccf489c3c515fbcb382ed244c93a6c25c0362e5d2f7f27d53487f504ed479'),
            ('terrain_ground_assets_open', '5fcc19972eaae0ae7fc93232a0e7c7d4ab8b5d22afc0c21a28c496dae3194104'),
            ('terrain_ground_grass_draw', 'c9ba152f9a8cba5c5e2d272e11c4ae4e9b3b36fcc208c402a37cfd0d1311fa26'),
            ('terrain_ground_path_draw', '286b75b4747e3877e3b1d324eaef3c0cb83a949126d78178a677a2a58ae0a48d'),
        ), (
            'assets/Tiles/Bridge/Bridge_Wood.png',
            'assets/Tiles/FarmLand/FarmLand_Tile.png',
            'assets/Tiles/Grass/Grass_1_Middle.png',
            'assets/Tiles/Grass/Grass_2_Middle.png',
            'assets/Tiles/Grass/Grass_3_Middle.png',
            'assets/Tiles/Grass/Grass_4_Middle.png',
            'assets/Tiles/Grass/Path_Middle.png',
            'assets/Tiles/Pavement_Tiles.png',
            'assets/Tiles/Water/Water_Middle_Anim_1.png',
            'assets/Tiles/Water/Water_Stone_Tile_1.png',
            'assets/Tiles/Water/Water_Tile_1.png',
            'assets/Weather effects/Clouds.png',
            'assets/Weather effects/Wind_Anim.png',
        ), ('DrawTexturePro',)),
    ),
    'src/cozy_farm/terrain_pond_art.odin': (
        ((
            ('terrain_pond_shore_draw', '50373cfb8a6d089cb6d7ade83c30f16ce13efe1bbcd1d75fa0eba34a105b36c2'),
        ), (
        ), ('DrawTexturePro',)),
    ),
    'src/cozy_farm/terrain_pond_deck.odin': (
        ((
            ('terrain_pond_deck_draw', 'cb94eb1942fc2cb8189d20f014a75afbd0b8686270c67ec8a33665d3427304ad'),
        ), (
        ), ('DrawTexturePro',)),
    ),
    'src/cozy_farm/tool_audio.odin': (
        ((
            ('tool_audio_play', 'b5839b46bb5509267a0d8209c27e7419c280580326b0991924902dc00b61d320'),
        ), (
        ), ('LoadSoundFromWave',)),
    ),
    'src/cozy_farm/town_bench.odin': (
        ((
            ('@atlas_type_declarations', '1'),
            ('town_bench_assets_close', '0b3917cefad3b82545340f60b64fd20c45d83d65c08c611b40d2da36eb20e1e3'),
            ('town_bench_assets_open', 'c6a47eca34cec480116f53715c2e15b42f3199c473ee2cba3164cf356f206e33'),
            ('town_bench_post_draw', 'cb859b235acdd8db3a99a75be27b541a55f9317d651cc183601a4a11abae1cda'),
        ), (
            'assets/Outdoor decoration/Benches.png',
        ), ()),
    ),
    'src/cozy_farm/walk_route_turn.odin': (
        ((
            ('test_walk_route_turn_pixels', '6ce046d420343a83d7f96e5f955ee74f4cab4ffb34953da08eb44eaef9851e9f'),
            ('walk_route_turn_test_pixels', '0a0b7fefb4ef8eba91b06f4b5c48fc7813d1feda562cf0ffc10edadc737b08d0'),
        ), (
        ), ('BeginTextureMode', 'EndTextureMode', 'LoadImageFromTexture', 'LoadRenderTexture', 'UnloadImage', 'UnloadRenderTexture')),
    ),
    'src/cozy_farm/world_ambience_clouds.odin': (
        ((
            ('world_cloud_shadows_draw', 'b47fb0203102098d25c38db01e3e4620f173e3ff64458b6a178a89badb9de2bf'),
        ), (
        ), ('DrawEllipse', 'DrawTexturePro')),
    ),
    'src/cozy_farm/world_ambience_flowers.odin': (
        ((
            ('@atlas_type_declarations', '1'),
            ('seasonal_flowers_assets_close', 'f5edcd8747bd76c306c58b13f882989c0256d067c8db480de51453d56798d058'),
            ('seasonal_flowers_assets_open', '273bb6f074d178a0f9b2cda1bd15f6d910e190c9819b9612a58281337da8c84b'),
            ('seasonal_flowers_draw', '2bf5a6a1d6500e3c37a38a61460189151ff48d17acaf8bc8bde3646e460540ca'),
        ), (
            'assets/Outdoor decoration/Flowers.png',
        ), ()),
    ),
    'src/cozy_farm/world_ambience_rain.odin': (
        ((
            ('@atlas_type_declarations', '1'),
            ('rain_impact_assets_close', '30e696c287e2e20a5520d5a8ed7c61a0fdaa62c0d4aebed540f012fbcf6dece7'),
            ('rain_impact_assets_open', '8e73d6da026fd04d82ebe155cd28c9b9dd4d07f7d5550caf26ed3bde1532dff5'),
            ('rain_impact_draw', '98aea9e713f736a1845d6a9ee2607940d9b652265fceac16210def9cf306cb33'),
        ), (
            'assets/Weather effects/Rain_Drop_Impact.png',
        ), ('DrawEllipse', 'DrawEllipseLines', 'DrawTexturePro')),
    ),
    'src/cozy_farm/world_ambience_wind.odin': (
        ((
            ('autumn_wind_qa_pixels', '499329c56e964b93517a131f0020515cc67ee8f4c3a4ce8e0dac79aaed897e92'),
            ('test_autumn_wind_draw_pixels', 'ddb73571299ecf90a4b1164d57ed7e49e11b38d6765507bd0db52da05123918d'),
            ('world_autumn_wind_draw', '8ba6c2e06ec77746b88c4ac7b6a5c0a249c650f42c5e96cf44cc075b36fb1607'),
        ), (
        ), ('BeginTextureMode', 'DrawTexturePro', 'EndTextureMode', 'LoadImageFromTexture', 'LoadRenderTexture', 'UnloadImage', 'UnloadRenderTexture')),
    ),
}


class AssetGateError(ValueError):
    """An unexpected runtime asset route, source path, or executable payload."""


@dataclass(frozen=True)
class CheckedSource:
    code: str
    reviewed_refs: frozenset[str]
    local_pngs: tuple[str, ...]


def _lex(raw: bytes) -> tuple[str, list[str], dict[int, str]]:
    text = raw.decode("utf-8-sig")
    mask: list[str] = []
    tokens: list[str] = []
    literals: dict[int, str] = {}
    pos = 0
    while pos < len(text):
        char = text[pos]
        if text.startswith("//", pos):
            end = text.find("\n", pos)
            end = len(text) if end < 0 else end
            mask.append(" " * (end-pos))
            pos = end
        elif text.startswith("/*", pos):
            end, depth = pos + 2, 1
            while end < len(text) and depth:
                if text.startswith("/*", end):
                    depth += 1
                    end += 2
                elif text.startswith("*/", end):
                    depth -= 1
                    end += 2
                else:
                    end += 1
            if depth:
                raise AssetGateError("unterminated Odin block comment")
            mask.append(" " * (end-pos))
            pos = end
        elif char in ('"', "'", "`"):
            end = pos + 1
            while end < len(text) and text[end] != char:
                end += 2 if char != "`" and text[end] == "\\" else 1
            if end >= len(text):
                raise AssetGateError("unterminated Odin literal")
            raw_literal = text[pos:end+1]
            literals[len(tokens)] = raw_literal
            tokens.append(raw_literal)
            mask.append(" " * len(raw_literal))
            pos = end + 1
        elif char.isspace():
            mask.append(char)
            pos += 1
        else:
            token = _BODY_TOKEN.match(text, pos)
            if token is None:
                raise AssetGateError("could not tokenize Odin source")
            tokens.append(token[0])
            mask.append(token[0])
            pos = token.end()
    return "".join(mask), tokens, literals


def _attribute_check(pathname: str, tokens: list[str], literals: dict[int, str]) -> tuple[str, ...]:
    for i, token in enumerate(tokens[:-1]):
        directive = tokens[i+1].casefold()
        if token == "#" and (directive in _EMBED_DIRECTIVES or directive.startswith(("load", "embed"))):
            raise AssetGateError(f"Odin #{tokens[i+1]} is not permitted in the QA compiler sources")
        if token=="foreign" and tokens[i+1]=="import":
            leaf=pathname.rsplit("/",1)[-1]
            alias=_ALLOWED_KERNEL_IMPORTS.get(leaf)
            if (alias is None or pathname not in {leaf,"src/cozy_farm/"+leaf}
                or tokens[i+2:i+4]!=[alias,'"system:Kernel32.lib"']):
                raise AssetGateError("unreviewed foreign library import")
    paths: list[str] = []
    for i, literal in literals.items():
        # Odin import declarations place the optional identifier immediately
        # before a single path literal; no alias, using, or wrapper loophole.
        prefix = tokens[max(0,i-2):i]
        if "import" in prefix:
            value = literal[1:-1]
            if value.startswith("vendor:") or value.casefold().startswith("vendor\\"):
                alias = "" if prefix[-1] == "import" else prefix[-1]
                import_index = i-1 if not alias else i-2
                if import_index>0 and tokens[import_index-1]=="using":
                    raise AssetGateError("using Raylib import would bypass scoped symbol review")
                if value == "vendor:raylib/rlgl" and alias=="rgl" and pathname in {
                    "src/cozy_farm/photo.odin", "src/cozy_farm/native_dpi_probe.odin",
                }:
                    continue  # Its one readback flush is pinned at procedure level.
                if value != "vendor:raylib":
                    raise AssetGateError("unreviewed vendor/graphics import")
                if alias not in {"", "rl", "raylib"}:
                    raise AssetGateError("unreviewed Raylib import alias")
        path = literal[1:-1]
        if path.casefold().startswith(("assets/", "assets\\")):
            if not _SAFE_ASSET_PATH.fullmatch(path) or any(x in (".", "..") for x in path.split("/")):
                raise AssetGateError("unreviewed local asset path form")
            paths.append(path)
    return tuple(sorted(paths))


def _sensitive_ref(symbol: str) -> bool:
    return (symbol != "LoadImageFromScreen"
            and (symbol in _RESOURCE_EXACT or symbol.startswith(_RESOURCE_PREFIX)))


def _procedure_spans(tokens: list[str]) -> list[tuple[int, int, str]]:
    spans = []
    i = 0
    while i+3 < len(tokens):
        if not _SIMPLE_IDENT.fullmatch(tokens[i]) or tokens[i+1:i+4] != [":", ":", "proc"]:
            i += 1
            continue
        j = i+4
        parens = 0
        brackets = 0
        while j < len(tokens):
            t = tokens[j]
            if t=="(":
                parens += 1
            elif t==")":
                parens -= 1
            elif t=="[":
                brackets += 1
            elif t=="]":
                brackets -= 1
            elif t=="{" and not parens and not brackets:
                break
            elif t in (";", "}") and not parens and not brackets:
                break
            j += 1
        if j >= len(tokens) or tokens[j] != "{":
            i += 1
            continue
        end, depth = j+1, 1
        while end < len(tokens) and depth:
            depth += int(tokens[end]=="{")-int(tokens[end]=="}")
            end += 1
        if depth:
            raise AssetGateError("unterminated Odin procedure")
        spans.append((i, end, tokens[i]))
        i = end
    return spans


def _review_material(pathname: str, raw: bytes) -> tuple[str, tuple[tuple[str, str], ...], tuple[str, ...], frozenset[str]]:
    """Canonical comparison material; a caller cannot auto-approve its result."""
    code, tokens, literals = _lex(raw)
    pngs = _attribute_check(pathname, tokens, literals)
    refs: set[str] = set()
    checks = set()
    for i in range(len(tokens)-2):
        if tokens[i+1]!=".":
            continue
        if tokens[i] in ("rl", "raylib") and _sensitive_ref(tokens[i+2]):
            refs.add(tokens[i+2])
            checks.add(i)
        elif tokens[i]=="rgl":
            if tokens[i+2]!="DrawRenderBatchActive":
                raise AssetGateError("unreviewed low-level Raylib operation")
            refs.add("rlgl.DrawRenderBatchActive")
            checks.add(i)
    for i, token in enumerate(tokens):
        if token in _ATLAS_HELPERS:
            checks.add(i)
    sites = []
    for start, end, name in _procedure_spans(tokens):
        found = {i for i in checks if start<=i<end}
        if not found:
            continue
        sites.append((name, hashlib.sha256("\0".join(tokens[start:end]).encode("utf-8")).hexdigest()))
        checks -= found
    # Exact count of package-level declarations containing atlas types. Their
    # values contain no raw data or arbitrary loader; all their consumers are
    # separately pinned, and complete compiler artifacts are scanned below.
    if any(tokens[i] != "Character_Atlas" for i in checks):
        raise AssetGateError("asset operations outside a reviewed named procedure")
    if checks:
        sites.append(("@atlas_type_declarations", str(len(checks))))
    return code, tuple(sorted(sites)), pngs, frozenset(refs)


def check_source(path: str, raw: bytes) -> CheckedSource:
    try:
        code, sites, pngs, refs = _review_material(path, raw)
    except (UnicodeError, AssetGateError) as exc:
        raise AssetGateError(f"{path}: {exc}") from exc
    if sites or pngs or refs:
        if (sites, pngs, tuple(sorted(refs))) not in REVIEWED_RUNTIME.get(path, ()):
            raise AssetGateError(f"{path}: unreviewed runtime asset call/shape/path; restricted to exact reviewed sites")
    return CheckedSource(code, refs, pngs)


def require_asset_free_names(paths: Iterable[str]) -> int:
    rows = tuple(paths)
    for name in rows:
        lower = name.casefold()
        if (lower.startswith("assets/") and name != "assets/.gitignore") or Path(lower).suffix in BLOCKED_FILE_EXTENSIONS:
            raise AssetGateError(f"Tracked or staged asset payload prohibited: {name!r}")
    return len(rows)


def tracked_source_inventory(root: Path) -> dict:
    # Plain source exports can still be compiled in the verified exact stage;
    # Git/receipt eligibility is independently checked by release provenance.
    if not (root/".git").exists():
        return {"git_asset_inventory_checked": False}
    tree = _git(root, "ls-tree", "-r", "-z", "--name-only", "HEAD")
    index = _git(root, "ls-files", "-z")
    names = {value.decode("utf-8", errors="surrogateescape")
             for raw in (tree,index) for value in raw.split(b"\0") if value}
    return {"git_asset_inventory_checked": True, "asset_free_tracked_or_index_paths": require_asset_free_names(names)}


def stage_odin_source(stage: Path, files: list[tuple[str, bytes]]) -> None:
    try:
        names = [n for n,_ in files]
        require_asset_free_names(names)
        if len(names)!=len(set(names)) or odin_manifest_paths(names)!=sorted(names):
            raise AssetGateError("compiler stage must contain only canonical Odin sources")
        if stage.exists() or stage.is_symlink():
            raise AssetGateError("compiler source stage must be new and empty")
        stage.mkdir()
        for name, raw in files:
            copy = stage.joinpath(*name.split("/"))
            copy.parent.mkdir(parents=True, exist_ok=True)
            with copy.open("xb") as fp:
                fp.write(raw)
        verify_exact_source_stage(stage, files)
    except (OSError, SourceLayoutError) as exc:
        raise AssetGateError(f"Could not stage audited source: {exc}") from exc


def verify_exact_source_stage(stage: Path, files: list[tuple[str, bytes]]) -> None:
    expected: set[str] = set()
    for name, _ in files:
        parts = name.split("/")
        expected.update("/".join(parts[:i]) for i in range(1,len(parts)+1))
    if stage.is_symlink() or getattr(stage, "is_junction", lambda: False)():
        raise AssetGateError("compiler stage may not be redirected")
    inventory = set()
    for entry in stage.rglob("*"):
        if entry.is_symlink() or getattr(entry, "is_junction", lambda: False)():
            raise AssetGateError("redirected path in exact compiler source stage")
        inventory.add(entry.relative_to(stage).as_posix())
    if inventory != expected:
        raise AssetGateError("unexpected file or directory in exact compiler source stage")
    actual, _ = read_odin_sources(stage)
    if actual != sorted(files):
        raise AssetGateError("staged Odin bytes do not match the audited inputs")


def read_known_local_sheets(root: Path, paths: Iterable[str]) -> list[bytes]:
    """Only inspect declared local, bounded, regular PNGs; never disclose names or hashes."""
    root = root.resolve()
    out = []
    for name in sorted(set(paths)):
        if not _SAFE_ASSET_PATH.fullmatch(name) or any(x in (".", "..") for x in name.split("/")):
            raise AssetGateError("invalid reviewed asset fingerprint lookup")
        candidate = root.joinpath(*name.split("/"))
        # Local fingerprint matching is optional. A missing, redirected or
        # inaccessible pack must neither be followed nor leaked in the QA log.
        try:
            info = candidate.lstat()
            if (not stat.S_ISREG(info.st_mode) or candidate.is_symlink() or
                info.st_size>MAX_SHEET_BYTES or candidate.resolve(strict=True)!=candidate):
                continue
            with candidate.open("rb") as sheet:
                raw = sheet.read(MAX_SHEET_BYTES+1)
        except (OSError,RuntimeError):
            continue
        if len(raw)<=MAX_SHEET_BYTES and raw.startswith(PNG_SIGNATURE):
            out.append(raw)
    return out


def _complete_png(data: bytes, start: int) -> bool:
    offset, chunks, idat = start+8, 0, False
    view = memoryview(data)
    while offset+12 <= len(data) and chunks < 16384:
        length = int.from_bytes(view[offset:offset+4], "big")
        finish = offset+12+length
        if length>MAX_EXECUTABLE_BYTES or finish>len(data):
            return False
        name = data[offset+4:offset+8]
        if (not all(65<=c<=90 or 97<=c<=122 for c in name)
            or zlib.crc32(view[offset+4:finish-4])!=int.from_bytes(view[finish-4:finish], "big")):
            return False
        if chunks==0:
            if length!=13 or name!=b"IHDR":
                return False
            width,height=struct.unpack_from(">II",view,offset+8)
            if width==0 or height==0 or width>0x7fff_ffff or height>0x7fff_ffff:
                return False
        if name==b"IDAT":
            idat = True
        elif name==b"IEND":
            return length==0 and idat
        offset = finish
        chunks += 1
    return False


def scan_executable_bytes(data: bytes, known_sheets=(), *, require_pe: bool=False) -> dict:
    if len(data)>MAX_EXECUTABLE_BYTES:
        raise AssetGateError("Executable exceeds bounded payload inspection")
    pe = len(data)>0x44 and data[:2]==b"MZ"
    if pe:
        pointer = struct.unpack_from("<I",data,0x3c)[0]
        pe = 0x40<=pointer<=len(data)-24 and data[pointer:pointer+4]==b"PE\0\0"
    if require_pe and not pe:
        raise AssetGateError("Windows PE header is required for compiler payload evidence")
    count = 0
    position = data.find(PNG_SIGNATURE)
    while position>=0:
        count += 1
        if count>MAX_SIGNATURES:
            raise AssetGateError("Too many signatures for bounded executable inspection")
        if _complete_png(data,position):
            raise AssetGateError("Executable contains a complete PNG payload")
        position = data.find(PNG_SIGNATURE,position+1)
    known = tuple(sheet for sheet in known_sheets if sheet)
    if any(sheet in data for sheet in known):
        raise AssetGateError("Executable contains bytes matching a known local asset")
    return {"windows_pe": pe, "png_signatures": count, "complete_png_streams": 0,
            "local_sheet_fingerprints_checked": len(known), "known_local_asset_matches": 0,
            "inspected_executable_sha256": hashlib.sha256(data).hexdigest()}


def scan_executable_payload(path: Path, known_sheets=(), *, require_pe: bool=False) -> dict:
    try:
        with path.open("rb") as fp:
            raw = fp.read(MAX_EXECUTABLE_BYTES+1)
    except OSError as exc:
        raise AssetGateError(f"Could not inspect executable payload: {exc}") from exc
    return scan_executable_bytes(raw,known_sheets,require_pe=require_pe)
