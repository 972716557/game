using System.Collections.Generic;
using System.IO;
using UnityEngine;
using UnityEngine.InputSystem;
using UnityEngine.UI;

namespace EvaniaDemo
{
    public sealed class EvaniaDemoBootstrap : MonoBehaviour
    {
        private const float PixelsPerUnit = 32f;
        private const float Speed = 3.35f;
        private const float AttackDuration = 0.32f;
        private const float AttackHitTime = 0.14f;
        private const float AttackRange = 1.22f;

        private readonly List<SceneTarget> targets = new List<SceneTarget>();
        private readonly HashSet<string> inventory = new HashSet<string>();
        private readonly List<string> log = new List<string>();

        private Camera demoCamera;
        private Transform player;
        private SpriteRenderer playerRenderer;
        private Sprite[] playerIdleFrames;
        private Sprite[] playerWalkFrames;
        private Sprite[] playerRunFrames;
        private Sprite[] playerAttackFrames;
        private bool usesKaelActionSheet;
        private Transform monster;
        private SpriteRenderer monsterRenderer;
        private Sprite[] monsterIdleFrames;
        private Sprite[] monsterHitFrames;
        private SpriteRenderer attackSlashRenderer;
        private SpriteRenderer hitSparkRenderer;
        private SceneTarget focused;
        private Text objectiveText;
        private Text hintText;
        private Text logText;
        private Text inventoryText;
        private Image dangerFill;

        private bool gateInspected;
        private bool monsterAwake;
        private bool monsterDefeated;
        private int monsterHp = 2;
        private float danger;
        private float clock;
        private float attackTimer;
        private float monsterHitTimer;
        private float hitSparkTimer;
        private bool attackHasConnected;
        private Vector2 lastMove = Vector2.down;
        private Vector2 attackDirection = Vector2.down;

        [RuntimeInitializeOnLoadMethod(RuntimeInitializeLoadType.AfterSceneLoad)]
        private static void AutoStart()
        {
            if (FindAnyObjectByType<EvaniaDemoBootstrap>() == null)
            {
                new GameObject("Evania HD-2D Pixel Prototype").AddComponent<EvaniaDemoBootstrap>();
            }
        }

        private void Awake()
        {
            CleanupTemplateScene();
            BuildCamera();
            BuildBackground();
            BuildPlayer();
            BuildMonster();
            BuildSceneTargets();
            BuildUi();
            AddLog("任务开始：沿石路前往森林遗迹大门。");
        }

        private void Update()
        {
            clock += Time.deltaTime;
            MovePlayer();
            UpdateFocus();
            UpdateMonster();
            UpdateCamera();
            UpdateUi();
        }

        private void CleanupTemplateScene()
        {
            foreach (var light in Object.FindObjectsByType<Light>(FindObjectsInactive.Exclude))
            {
                light.gameObject.SetActive(false);
            }

            foreach (var camera in Object.FindObjectsByType<Camera>(FindObjectsInactive.Exclude))
            {
                camera.gameObject.SetActive(false);
            }
        }

        private void BuildCamera()
        {
            var cameraObject = new GameObject("HD-2D Scene Camera");
            cameraObject.tag = "MainCamera";
            demoCamera = cameraObject.AddComponent<Camera>();
            demoCamera.orthographic = true;
            demoCamera.orthographicSize = 4.75f;
            demoCamera.clearFlags = CameraClearFlags.SolidColor;
            demoCamera.backgroundColor = new Color(0.025f, 0.03f, 0.035f);
            demoCamera.transform.position = new Vector3(0f, 0f, -10f);
        }

        private void BuildBackground()
        {
            var path = Path.Combine(Application.dataPath, "EvaniaDemo/Art/hd2d-forest-gate.png");
            if (!File.Exists(path))
            {
                MakeFallbackBackground();
                return;
            }

            var bytes = File.ReadAllBytes(path);
            var tex = new Texture2D(2, 2, TextureFormat.RGBA32, false);
            tex.LoadImage(bytes);
            tex.filterMode = FilterMode.Point;
            tex.wrapMode = TextureWrapMode.Clamp;

            var sprite = Sprite.Create(tex, new Rect(0, 0, tex.width, tex.height), new Vector2(0.5f, 0.5f), 100f);
            var go = new GameObject("HD-2D Forest Gate Background");
            go.transform.position = Vector3.zero;
            var sr = go.AddComponent<SpriteRenderer>();
            sr.sprite = sprite;
            sr.sortingOrder = -1000;
        }

        private void MakeFallbackBackground()
        {
            var tex = new Texture2D(320, 180, TextureFormat.RGBA32, false);
            Fill(tex, new Color32(28, 70, 46, 255));
            FillRect(tex, 145, 0, 30, 180, new Color32(132, 103, 61, 255));
            FillRect(tex, 112, 112, 96, 45, new Color32(82, 78, 72, 255));
            tex.filterMode = FilterMode.Point;
            tex.Apply();
            var sprite = Sprite.Create(tex, new Rect(0, 0, 320, 180), new Vector2(0.5f, 0.5f), 20f);
            var go = new GameObject("Fallback Forest Background");
            var sr = go.AddComponent<SpriteRenderer>();
            sr.sprite = sprite;
            sr.sortingOrder = -1000;
        }

        private void BuildPlayer()
        {
            usesKaelActionSheet = TryLoadKaelActionSheet(out playerIdleFrames, out playerWalkFrames, out playerRunFrames, out playerAttackFrames);
            if (!usesKaelActionSheet)
            {
                playerIdleFrames = MakePlayerFrames(PlayerAnim.Idle);
                playerWalkFrames = MakePlayerFrames(PlayerAnim.Walk);
                playerRunFrames = playerWalkFrames;
                playerAttackFrames = MakePlayerFrames(PlayerAnim.Attack);
            }

            var playerScale = usesKaelActionSheet ? 1f : 0.72f;
            player = MakeSpriteObject("Kael 流浪之刃", playerIdleFrames[0], new Vector2(0f, -3.85f), playerScale, 10).transform;
            playerRenderer = player.GetComponent<SpriteRenderer>();

            var slash = MakeSpriteObject("游刃斩击特效", MakeSlashSprite(), new Vector2(0f, 0f), 0.72f, 18);
            slash.transform.SetParent(player);
            slash.transform.localPosition = new Vector3(0.64f, 0.96f, 0f);
            attackSlashRenderer = slash.GetComponent<SpriteRenderer>();
            attackSlashRenderer.enabled = false;
        }

        private void BuildMonster()
        {
            monsterIdleFrames = MakeMonsterFrames(false);
            monsterHitFrames = MakeMonsterFrames(true);
            monster = MakeSpriteObject("守门怪物", monsterIdleFrames[0], new Vector2(2.5f, -2.2f), 0.72f, 8).transform;
            monsterRenderer = monster.GetComponent<SpriteRenderer>();

            var hitSpark = MakeSpriteObject("钢刃命中特效", MakeHitSparkSprite(), new Vector2(0f, 0f), 0.78f, 19);
            hitSpark.transform.SetParent(monster);
            hitSpark.transform.localPosition = new Vector3(0f, 0.62f, 0f);
            hitSparkRenderer = hitSpark.GetComponent<SpriteRenderer>();
            hitSparkRenderer.enabled = false;
        }

        private void BuildSceneTargets()
        {
            var gate = MakeMarker("遗迹大门调查点", new Vector2(0f, 1.65f), new Color32(105, 230, 255, 210));
            AddTarget(gate.transform, "按 E 调查遗迹大门", () =>
            {
                gateInspected = true;
                monsterAwake = true;
                AddLog("大门上的纹章亮起，守门怪物从树影中冲了出来。");
            });

            var torch = MakeMarker("火炬调查点", new Vector2(-2.65f, -2.35f), new Color32(255, 196, 88, 220));
            AddTarget(torch.transform, "按 E 取得火炬余烬", () =>
            {
                inventory.Add("火炬余烬");
                AddLog("取得火炬余烬。它能削弱守门怪物。");
            });

            AddTarget(monster, "按 E / 空格打击守门怪物", () =>
            {
                if (!monsterAwake)
                {
                    AddLog("怪物还没有靠近。先调查上方遗迹大门。");
                    return;
                }

                TryStartAttack();
            });
        }

        private GameObject MakeMarker(string name, Vector2 position, Color32 color)
        {
            var marker = MakeSpriteObject(name, MakeMarkerSprite(color), position, 0.48f, 20);
            var pulse = marker.AddComponent<PulseMarker>();
            pulse.baseScale = marker.transform.localScale;
            return marker;
        }

        private void BuildUi()
        {
            var canvas = new GameObject("HD-2D Quest UI").AddComponent<Canvas>();
            canvas.renderMode = RenderMode.ScreenSpaceOverlay;
            var scaler = canvas.gameObject.AddComponent<CanvasScaler>();
            scaler.uiScaleMode = CanvasScaler.ScaleMode.ScaleWithScreenSize;
            scaler.referenceResolution = new Vector2(1920f, 1080f);
            canvas.gameObject.AddComponent<GraphicRaycaster>();

            objectiveText = UiText("Objective", canvas.transform, new Vector2(34f, -28f), new Vector2(900f, 88f), 30, TextAnchor.UpperLeft);
            objectiveText.color = new Color(0.98f, 0.9f, 0.62f);
            Anchor(objectiveText.rectTransform, new Vector2(0f, 1f), new Vector2(0f, 1f));

            inventoryText = UiText("Inventory", canvas.transform, new Vector2(-34f, -28f), new Vector2(680f, 80f), 24, TextAnchor.UpperRight);
            inventoryText.color = new Color(0.78f, 0.96f, 0.88f);
            Anchor(inventoryText.rectTransform, new Vector2(1f, 1f), new Vector2(1f, 1f));

            hintText = UiText("Hint", canvas.transform, new Vector2(0f, 118f), new Vector2(900f, 70f), 30, TextAnchor.MiddleCenter);
            hintText.color = new Color(1f, 0.88f, 0.45f);
            Anchor(hintText.rectTransform, new Vector2(0.5f, 0f), new Vector2(0.5f, 0f));

            logText = UiText("Log", canvas.transform, new Vector2(34f, 34f), new Vector2(850f, 150f), 22, TextAnchor.LowerLeft);
            logText.color = new Color(0.92f, 0.86f, 0.72f);
            Anchor(logText.rectTransform, new Vector2(0f, 0f), new Vector2(0f, 0f));

            var dangerBack = UiPanel("Danger Back", canvas.transform, new Color(0.02f, 0.025f, 0.025f, 0.75f));
            Anchor(dangerBack.rectTransform, new Vector2(0.5f, 1f), new Vector2(0.5f, 1f));
            dangerBack.rectTransform.anchoredPosition = new Vector2(0f, -34f);
            dangerBack.rectTransform.sizeDelta = new Vector2(420f, 18f);

            dangerFill = UiPanel("Danger Fill", dangerBack.transform, new Color(0.9f, 0.18f, 0.1f, 0.92f));
            dangerFill.rectTransform.anchorMin = new Vector2(0f, 0f);
            dangerFill.rectTransform.anchorMax = new Vector2(0f, 1f);
            dangerFill.rectTransform.offsetMin = Vector2.zero;
            dangerFill.rectTransform.offsetMax = Vector2.zero;

            var controls = UiText("Controls", canvas.transform, new Vector2(0f, -24f), new Vector2(880f, 42f), 22, TextAnchor.UpperCenter);
            controls.text = "WASD / 方向键移动    Shift 奔跑    E 交互    空格 / J / 鼠标左键打击";
            controls.color = new Color(0.96f, 0.88f, 0.66f, 0.9f);
            Anchor(controls.rectTransform, new Vector2(0.5f, 1f), new Vector2(0.5f, 1f));
        }

        private void MovePlayer()
        {
            var input = Vector2.zero;
            if (KeyHeld(Key.A) || KeyHeld(Key.LeftArrow)) input.x -= 1f;
            if (KeyHeld(Key.D) || KeyHeld(Key.RightArrow)) input.x += 1f;
            if (KeyHeld(Key.W) || KeyHeld(Key.UpArrow)) input.y += 1f;
            if (KeyHeld(Key.S) || KeyHeld(Key.DownArrow)) input.y -= 1f;
            if (input.sqrMagnitude > 1f) input.Normalize();

            var running = (KeyHeld(Key.LeftShift) || KeyHeld(Key.RightShift)) && input.sqrMagnitude > 0.01f;
            var moveSpeed = Speed * (running ? 1.42f : 1f);
            var current = (Vector2)player.position;
            var next = current + new Vector2(input.x, input.y * 0.72f) * (moveSpeed * Time.deltaTime);
            next = ClampToScene(next);
            if (IsWalkable(next))
            {
                player.position = new Vector3(next.x, next.y, 0f);
            }
            else
            {
                var xOnly = new Vector2(next.x, current.y);
                var yOnly = new Vector2(current.x, next.y);
                if (IsWalkable(xOnly))
                {
                    player.position = new Vector3(xOnly.x, xOnly.y, 0f);
                }
                else if (IsWalkable(yOnly))
                {
                    player.position = new Vector3(yOnly.x, yOnly.y, 0f);
                }
            }

            if (playerRenderer != null && Mathf.Abs(input.x) > 0.05f)
            {
                playerRenderer.flipX = input.x < 0f;
            }

            if (input.sqrMagnitude > 0.01f)
            {
                lastMove = input.normalized;
            }

            if (AttackPressed())
            {
                TryStartAttack();
            }

            if (focused != null && KeyDown(Key.E))
            {
                focused.Complete();
            }

            UpdatePlayerAnimation(input, running);
        }

        private void UpdateFocus()
        {
            focused = null;
            var best = 0.85f;
            foreach (var target in targets)
            {
                if (target == null || !target.gameObject.activeInHierarchy)
                {
                    continue;
                }

                target.SetFocused(false);
                var distance = Vector2.Distance(player.position, target.transform.position);
                if (distance < best)
                {
                    best = distance;
                    focused = target;
                }
            }

            if (focused != null)
            {
                focused.SetFocused(true);
            }
        }

        private void UpdateMonster()
        {
            if (!monsterAwake || monsterDefeated || !monster.gameObject.activeSelf)
            {
                danger = Mathf.MoveTowards(danger, 0f, Time.deltaTime * 0.45f);
                UpdateMonsterAnimation(false);
                return;
            }

            var direction = (Vector2)player.position - (Vector2)monster.position;
            if (direction.sqrMagnitude > 0.22f)
            {
                var next = (Vector2)monster.position + direction.normalized * (Time.deltaTime * 0.85f);
                if (IsWalkable(next))
                {
                    monster.position = new Vector3(next.x, next.y, 0f);
                }
            }

            monster.localScale = Vector3.one * (0.72f + Mathf.Sin(clock * 8f) * 0.04f);
            UpdateMonsterAnimation(true);
            danger = Mathf.Clamp01(danger + Time.deltaTime * 0.05f);
        }

        private bool TryStartAttack()
        {
            if (attackTimer > 0.08f)
            {
                return false;
            }

            var direction = lastMove.sqrMagnitude > 0.01f ? lastMove.normalized : Vector2.down;
            if (monsterAwake && !monsterDefeated && monster.gameObject.activeSelf)
            {
                var toMonster = (Vector2)monster.position - (Vector2)player.position;
                if (toMonster.sqrMagnitude < AttackRange * AttackRange)
                {
                    direction = toMonster.normalized;
                }
            }

            attackDirection = direction;
            attackTimer = AttackDuration;
            attackHasConnected = false;
            if (attackSlashRenderer != null)
            {
                attackSlashRenderer.enabled = true;
                attackSlashRenderer.flipX = direction.x < -0.05f;
                attackSlashRenderer.transform.localPosition = new Vector3(attackSlashRenderer.flipX ? -0.64f : 0.64f, 0.96f, 0f);
            }

            if (playerRenderer != null && Mathf.Abs(direction.x) > 0.05f)
            {
                playerRenderer.flipX = direction.x < 0f;
            }

            return true;
        }

        private void UpdatePlayerAnimation(Vector2 input, bool running)
        {
            if (playerRenderer == null)
            {
                return;
            }

            if (attackTimer > 0f)
            {
                attackTimer -= Time.deltaTime;
                var elapsed = AttackDuration - attackTimer;
                if (!attackHasConnected && elapsed >= AttackHitTime)
                {
                    ResolveAttackHit();
                }

                var index = Mathf.Clamp(Mathf.FloorToInt(elapsed / 0.08f), 0, playerAttackFrames.Length - 1);
                playerRenderer.sprite = playerAttackFrames[index];
                if (attackSlashRenderer != null)
                {
                    attackSlashRenderer.enabled = attackTimer > 0.05f;
                }
                return;
            }

            if (attackSlashRenderer != null)
            {
                attackSlashRenderer.enabled = false;
            }

            if (input.sqrMagnitude > 0.01f)
            {
                var frames = running ? playerRunFrames : playerWalkFrames;
                var index = Mathf.FloorToInt(clock * (running ? 12f : 8f)) % frames.Length;
                playerRenderer.sprite = frames[index];
            }
            else
            {
                playerRenderer.sprite = playerIdleFrames[Mathf.FloorToInt(clock * 2f) % playerIdleFrames.Length];
            }
        }

        private void ResolveAttackHit()
        {
            attackHasConnected = true;
            if (!monsterAwake || monsterDefeated || !monster.gameObject.activeSelf)
            {
                return;
            }

            var toMonster = (Vector2)monster.position - (Vector2)player.position;
            if (toMonster.sqrMagnitude > AttackRange * AttackRange)
            {
                return;
            }

            var facing = attackDirection.sqrMagnitude > 0.01f ? attackDirection.normalized : Vector2.down;
            if (Vector2.Dot(facing, toMonster.normalized) < 0.12f && toMonster.sqrMagnitude > 0.36f)
            {
                return;
            }

            StrikeMonster();
        }

        private void StrikeMonster()
        {
            monsterHitTimer = 0.22f;
            hitSparkTimer = 0.16f;
            monsterHp--;
            if (monsterHp > 0)
            {
                AddLog("游刃斩命中。守门怪物被击退了一步，还没有倒下。");
                var push = ((Vector2)monster.position - (Vector2)player.position).normalized * 0.38f;
                var next = ClampToScene((Vector2)monster.position + push);
                if (IsWalkable(next))
                {
                    monster.position = new Vector3(next.x, next.y, 0f);
                }

                return;
            }

            monsterDefeated = true;
            monsterAwake = false;
            danger = 0f;
            monster.gameObject.SetActive(false);
            inventory.Add("守门残片");
            AddLog("守门怪物被游刃斩击退。现在可以进入遗迹大门。");
        }

        private void UpdateMonsterAnimation(bool moving)
        {
            if (monsterRenderer == null)
            {
                return;
            }

            if (monsterHitTimer > 0f)
            {
                monsterHitTimer -= Time.deltaTime;
                monsterRenderer.sprite = monsterHitFrames[Mathf.FloorToInt(clock * 18f) % monsterHitFrames.Length];
                if (hitSparkRenderer != null)
                {
                    hitSparkTimer -= Time.deltaTime;
                    hitSparkRenderer.enabled = hitSparkTimer > 0f && Mathf.FloorToInt(clock * 28f) % 2 == 0;
                    hitSparkRenderer.transform.localScale = Vector3.one * (1f + (0.16f - Mathf.Max(hitSparkTimer, 0f)) * 2.8f);
                }

                return;
            }

            if (hitSparkRenderer != null)
            {
                hitSparkRenderer.enabled = false;
            }

            monsterRenderer.sprite = monsterIdleFrames[Mathf.FloorToInt(clock * (moving ? 7f : 3f)) % monsterIdleFrames.Length];
        }

        private static Vector2 ClampToScene(Vector2 point)
        {
            return new Vector2(Mathf.Clamp(point.x, -6.9f, 6.9f), Mathf.Clamp(point.y, -4.05f, 2.15f));
        }

        private static bool IsWalkable(Vector2 point)
        {
            if (point.y < -3.18f && Mathf.Abs(point.x) < 4.4f)
            {
                return true;
            }

            var pathCenter = Mathf.Lerp(0.0f, 0.12f, Mathf.InverseLerp(-3.2f, 1.65f, point.y));
            var pathHalfWidth = Mathf.Lerp(1.25f, 0.55f, Mathf.InverseLerp(-3.2f, 1.65f, point.y));
            var onMainPath = point.y >= -3.35f && point.y <= 1.85f && Mathf.Abs(point.x - pathCenter) <= pathHalfWidth;
            var onGatePlatform = point.y >= 1.05f && point.y <= 2.15f && Mathf.Abs(point.x) <= 2.15f;
            var onTorchPocket = Vector2.Distance(point, new Vector2(-2.65f, -2.35f)) < 1.0f;
            var onMonsterPocket = Vector2.Distance(point, new Vector2(2.35f, -2.15f)) < 1.25f;
            return onMainPath || onGatePlatform || onTorchPocket || onMonsterPocket;
        }

        private void UpdateCamera()
        {
            var target = new Vector3(Mathf.Clamp(player.position.x, -1.35f, 1.35f), Mathf.Clamp(player.position.y + 0.42f, -1.45f, 0.8f), -10f);
            demoCamera.transform.position = target;
        }

        private void UpdateUi()
        {
            if (monsterDefeated)
            {
                objectiveText.text = "任务：进入上方遗迹大门。";
            }
            else if (monsterAwake)
            {
                objectiveText.text = "任务：守门怪物出现了，靠近后按 E / 空格 / J 击退它。";
            }
            else if (gateInspected)
            {
                objectiveText.text = "任务：准备迎战守门怪物。";
            }
            else
            {
                objectiveText.text = "任务：沿石路前进，调查上方遗迹大门。";
            }

            inventoryText.text = inventory.Count == 0 ? "背包：空" : "背包：" + string.Join("，", inventory);
            hintText.text = focused == null ? "" : focused.Hint;
            dangerFill.rectTransform.anchorMax = new Vector2(danger, 1f);
            logText.text = string.Join("\n", log);
        }

        private GameObject MakeSpriteObject(string name, Sprite sprite, Vector2 position, float scale, int sortingOrder)
        {
            var go = new GameObject(name);
            go.transform.position = new Vector3(position.x, position.y, 0f);
            go.transform.localScale = Vector3.one * scale;
            var sr = go.AddComponent<SpriteRenderer>();
            sr.sprite = sprite;
            sr.sortingOrder = sortingOrder;
            return go;
        }

        private void AddTarget(Transform target, string hint, System.Action action)
        {
            var sceneTarget = target.gameObject.AddComponent<SceneTarget>();
            sceneTarget.Setup(hint, action);
            targets.Add(sceneTarget);
        }

        private void AddLog(string entry)
        {
            if (log.Count >= 4)
            {
                log.RemoveAt(0);
            }

            log.Add("- " + entry);
        }

        private static bool KeyHeld(Key key)
        {
            return Keyboard.current != null && Keyboard.current[key].isPressed;
        }

        private static bool KeyDown(Key key)
        {
            return Keyboard.current != null && Keyboard.current[key].wasPressedThisFrame;
        }

        private static bool AttackPressed()
        {
            var keyboardAttack = Keyboard.current != null && (Keyboard.current.spaceKey.wasPressedThisFrame || Keyboard.current.jKey.wasPressedThisFrame);
            var mouseAttack = Mouse.current != null && Mouse.current.leftButton.wasPressedThisFrame;
            return keyboardAttack || mouseAttack;
        }

        private static bool TryLoadKaelActionSheet(out Sprite[] idle, out Sprite[] walk, out Sprite[] run, out Sprite[] attack)
        {
            idle = null;
            walk = null;
            run = null;
            attack = null;

            var path = Path.Combine(Application.dataPath, "Art/Characters/Kael/kael_action_sheet.png");
            if (!File.Exists(path))
            {
                return false;
            }

            var bytes = File.ReadAllBytes(path);
            var tex = new Texture2D(2, 2, TextureFormat.RGBA32, false);
            if (!tex.LoadImage(bytes))
            {
                return false;
            }

            tex.name = "Kael Action Sheet";
            tex.filterMode = FilterMode.Bilinear;
            tex.wrapMode = TextureWrapMode.Clamp;

            var frames = SliceKaelSheet(tex, 4, 3, 1.52f);
            if (frames.Length < 12)
            {
                return false;
            }

            idle = new[] { frames[0] };
            walk = TryLoadKaelWalkSheet() ?? new[] { frames[2], frames[3], frames[2], frames[3] };
            run = TryLoadKaelRunSheet() ?? new[] { frames[4], frames[5], frames[4], frames[5] };
            attack = new[] { frames[6], frames[7], frames[8], frames[9] };
            return true;
        }

        private static Sprite[] TryLoadKaelWalkSheet()
        {
            var path = Path.Combine(Application.dataPath, "Art/Characters/Kael/kael_walk_sheet.png");
            if (!File.Exists(path))
            {
                return null;
            }

            var bytes = File.ReadAllBytes(path);
            var tex = new Texture2D(2, 2, TextureFormat.RGBA32, false);
            if (!tex.LoadImage(bytes))
            {
                return null;
            }

            tex.name = "Kael Dedicated Walk Sheet";
            tex.filterMode = FilterMode.Bilinear;
            tex.wrapMode = TextureWrapMode.Clamp;
            return SliceHorizontalSheet(tex, 8, 1.48f, "Kael Walk Frame ");
        }

        private static Sprite[] TryLoadKaelRunSheet()
        {
            var path = Path.Combine(Application.dataPath, "Art/Characters/Kael/kael_run_sheet.png");
            if (!File.Exists(path))
            {
                return null;
            }

            var bytes = File.ReadAllBytes(path);
            var tex = new Texture2D(2, 2, TextureFormat.RGBA32, false);
            if (!tex.LoadImage(bytes))
            {
                return null;
            }

            tex.name = "Kael Dedicated Run Sheet";
            tex.filterMode = FilterMode.Bilinear;
            tex.wrapMode = TextureWrapMode.Clamp;
            return SliceHorizontalSheet(tex, 6, 1.42f, "Kael Run Frame ");
        }

        private static Sprite[] SliceHorizontalSheet(Texture2D tex, int frameCount, float desiredWorldHeight, string frameNamePrefix)
        {
            var cellWidth = tex.width / frameCount;
            var ppu = tex.height / desiredWorldHeight;
            var sprites = new List<Sprite>(frameCount);

            for (var index = 0; index < frameCount; index++)
            {
                var rect = new Rect(index * cellWidth, 0, cellWidth, tex.height);
                var sprite = Sprite.Create(tex, rect, FindFrameFootPivot(tex, rect), ppu);
                sprite.name = frameNamePrefix + index;
                sprites.Add(sprite);
            }

            return sprites.ToArray();
        }

        private static Sprite[] SliceKaelSheet(Texture2D tex, int columns, int rows, float desiredWorldHeight)
        {
            var cellWidth = tex.width / columns;
            var cellHeight = tex.height / rows;
            var ppu = cellHeight / desiredWorldHeight;
            var sprites = new List<Sprite>(columns * rows);

            for (var row = 0; row < rows; row++)
            {
                for (var col = 0; col < columns; col++)
                {
                    var rect = new Rect(col * cellWidth, tex.height - ((row + 1) * cellHeight), cellWidth, cellHeight);
                    var sprite = Sprite.Create(tex, rect, FindFrameFootPivot(tex, rect), ppu);
                    sprite.name = "Kael Action Frame " + row + "-" + col;
                    sprites.Add(sprite);
                }
            }

            return sprites.ToArray();
        }

        private static Vector2 FindFrameFootPivot(Texture2D tex, Rect rect)
        {
            var minY = int.MaxValue;
            var footMinX = int.MaxValue;
            var footMaxX = int.MinValue;
            var x0 = Mathf.RoundToInt(rect.xMin);
            var y0 = Mathf.RoundToInt(rect.yMin);
            var width = Mathf.RoundToInt(rect.width);
            var height = Mathf.RoundToInt(rect.height);
            var footBand = Mathf.Max(18, Mathf.RoundToInt(height * 0.24f));

            for (var y = 0; y < height; y++)
            {
                for (var x = 0; x < width; x++)
                {
                    if (tex.GetPixel(x0 + x, y0 + y).a <= 0.08f)
                    {
                        continue;
                    }

                    if (y < minY)
                    {
                        minY = y;
                        footMinX = x;
                        footMaxX = x;
                    }

                    if (minY != int.MaxValue && y <= minY + footBand)
                    {
                        footMinX = Mathf.Min(footMinX, x);
                        footMaxX = Mathf.Max(footMaxX, x);
                    }
                }
            }

            if (minY == int.MaxValue || footMinX == int.MaxValue)
            {
                return new Vector2(0.5f, 0.04f);
            }

            var footCenterX = (footMinX + footMaxX) * 0.5f;
            return new Vector2(Mathf.Clamp01(footCenterX / width), Mathf.Clamp01(minY / (float)height));
        }

        private static Sprite[] MakePlayerFrames(PlayerAnim anim)
        {
            return new[]
            {
                MakePlayerSprite(anim, 0),
                MakePlayerSprite(anim, 1),
                MakePlayerSprite(anim, 2),
                MakePlayerSprite(anim, 3),
            };
        }

        private static Sprite MakePlayerSprite(PlayerAnim anim, int frame)
        {
            return PixelSprite("Kael Wandering Blade " + anim + " " + frame, 104, 80, tex =>
            {
                Clear(tex);
                var walk = anim == PlayerAnim.Walk ? frame % 4 : 0;
                var step = walk == 1 || walk == 2 ? 2 : 0;
                var capeLift = anim == PlayerAnim.Walk ? frame % 4 - 1 : 0;
                var attack = anim == PlayerAnim.Attack ? frame : -1;
                var lean = attack >= 0 ? Mathf.Min(frame + 1, 3) * 3 : 0;
                var reach = attack >= 0 ? Mathf.Min(frame + 1, 3) * 6 : 0;
                var x = 36 + lean;
                var y = capeLift;

                var outline = new Color32(12, 11, 13, 255);
                var hairDark = new Color32(20, 18, 21, 255);
                var hairMid = new Color32(43, 37, 38, 255);
                var skin = new Color32(203, 148, 108, 255);
                var skinShade = new Color32(143, 92, 70, 255);
                var coat = new Color32(24, 26, 32, 255);
                var coatMid = new Color32(45, 48, 56, 255);
                var scarf = new Color32(143, 36, 39, 255);
                var scarfDark = new Color32(83, 22, 26, 255);
                var leather = new Color32(103, 66, 43, 255);
                var leatherDark = new Color32(48, 35, 29, 255);
                var steel = new Color32(171, 171, 168, 255);
                var steelLight = new Color32(236, 234, 225, 255);
                var steelDark = new Color32(86, 87, 88, 255);
                var boot = new Color32(38, 32, 29, 255);

                FillRect(tex, x + 5, 7 + step, 9, 25, outline);
                FillRect(tex, x + 23, 7 - step, 9, 25, outline);
                FillRect(tex, x + 7, 8 + step, 6, 23, boot);
                FillRect(tex, x + 24, 8 - step, 6, 23, boot);
                FillRect(tex, x + 4, 5 + step, 13, 5, leatherDark);
                FillRect(tex, x + 22, 5 - step, 13, 5, leatherDark);
                FillRect(tex, x + 5, 18 + step, 10, 5, leather);
                FillRect(tex, x + 22, 18 - step, 10, 5, leather);
                FillRect(tex, x + 7, 25 + step, 8, 6, steel);
                FillRect(tex, x + 24, 25 - step, 8, 6, steel);
                DrawLine(tex, x + 7, 30 + step, x + 15, 25 + step, steelLight);
                DrawLine(tex, x + 24, 30 - step, x + 32, 25 - step, steelLight);

                FillRect(tex, x + 3, 30 + y, 31, 23, outline);
                FillRect(tex, x + 6, 31 + y, 25, 21, coat);
                FillRect(tex, x + 12, 32 + y, 9, 19, coatMid);
                FillRect(tex, x + 1, 39 + y, 8, 12, coat);
                FillRect(tex, x + 30, 39 + y, 8 + reach, 10, coat);
                FillRect(tex, x + 34 + reach, 40 + y, 6, 6, skin);

                DrawLine(tex, x + 4, 53 + y, x + 29, 30 + y, leather);
                DrawLine(tex, x + 5, 42 + y, x + 34, 42 + y, leatherDark);
                FillRect(tex, x + 17, 39 + y, 7, 5, steel);
                FillRect(tex, x + 27, 32 + y, 10, 6, leather);
                FillRect(tex, x + 30, 28 + y, 5, 10, leatherDark);

                FillRect(tex, x + 32, 47 + y, 15, 12, outline);
                FillRect(tex, x + 34, 48 + y, 12, 10, steel);
                FillRect(tex, x + 37, 51 + y, 9, 5, steelLight);
                DrawLine(tex, x + 34, 58 + y, x + 47, 48 + y, steelDark);
                FillRect(tex, x + 38, 31 + y, 6, 18, steel);
                DrawLine(tex, x + 39, 47 + y, x + 43, 32 + y, steelLight);

                FillRect(tex, x + 10, 51, 15, 11, skin);
                FillRect(tex, x + 9, 50, 17, 3, skinShade);
                FillRect(tex, x + 7, 60, 20, 6, hairDark);
                DrawLine(tex, x + 8, 65, x - 2, 57, hairDark);
                DrawLine(tex, x + 13, 66, x + 5, 72, hairDark);
                DrawLine(tex, x + 20, 66, x + 21, 75, hairDark);
                DrawLine(tex, x + 25, 63, x + 35, 58, hairDark);
                DrawLine(tex, x + 24, 61, x + 34, 67, hairMid);
                DrawLine(tex, x + 12, 61, x + 4, 61, hairMid);
                Set(tex, x + 13, 55, new Color32(78, 88, 98, 255));
                Set(tex, x + 22, 55, new Color32(78, 88, 98, 255));

                FillRect(tex, x + 4, 47 + y, 31, 7, scarf);
                FillRect(tex, x + 8, 43 + y, 23, 6, scarfDark);
                FillRect(tex, x - 8, 45 + y, 16, 7, scarf);
                DrawLine(tex, x - 6, 45 + y, x - 24 - frame, 53 + y, scarf);
                DrawLine(tex, x - 4, 42 + y, x - 21 - frame, 38 + y, scarfDark);
                DrawLine(tex, x + 9, 39 + y, x - 15 - frame, 22 + y, scarfDark);
                DrawLine(tex, x + 11, 36 + y, x - 11 - frame, 16 + y, scarf);

                if (anim == PlayerAnim.Attack)
                {
                    DrawLine(tex, x + 39, 47, x + 38 + reach, 67 - frame * 10, steelLight);
                    DrawLine(tex, x + 40, 46, x + 38 + reach, 66 - frame * 10, steelDark);
                    DrawLine(tex, x + 43, 45, x + 40 + reach, 63 - frame * 10, steel);
                    DrawLine(tex, x + 5, 42, x - 23, 26 + frame * 4, scarf);
                    DrawLine(tex, x + 6, 39, x - 18, 17 + frame * 4, scarfDark);
                }
            });
        }

        private static Sprite[] MakeMonsterFrames(bool hit)
        {
            return new[]
            {
                MakeMonsterSprite(hit, 0),
                MakeMonsterSprite(hit, 1),
                MakeMonsterSprite(hit, 2),
                MakeMonsterSprite(hit, 3),
            };
        }

        private static Sprite MakeMonsterSprite(bool hit, int frame)
        {
            return PixelSprite("Small Gate Monster " + (hit ? "Hit " : "Idle ") + frame, 56, 46, tex =>
            {
                Clear(tex);
                var body = hit && frame % 2 == 0 ? new Color32(190, 78, 58, 255) : new Color32(101, 45, 35, 255);
                var bob = frame % 2;
                FillRect(tex, 14, 10 + bob, 28, 24, body);
                FillRect(tex, 19, 29 + bob, 18, 10, new Color32(63, 31, 27, 255));
                FillRect(tex, 8 - bob, 21, 9, 8, new Color32(73, 43, 27, 255));
                FillRect(tex, 39 + bob, 21, 9, 8, new Color32(73, 43, 27, 255));
                DrawLine(tex, 13, 27, 2 + bob * 2, 36, new Color32(79, 50, 29, 255));
                DrawLine(tex, 42, 27, 53 - bob * 2, 36, new Color32(79, 50, 29, 255));
                FillRect(tex, 21, 26 + bob, 4, 3, new Color32(255, 94, 55, 255));
                FillRect(tex, 32, 26 + bob, 4, 3, new Color32(255, 94, 55, 255));
            });
        }

        private static Sprite MakeSlashSprite()
        {
            return PixelSprite("Wayfarer Slash", 44, 30, tex =>
            {
                Clear(tex);
                DrawLine(tex, 4, 6, 38, 24, new Color32(235, 232, 224, 235));
                DrawLine(tex, 5, 5, 39, 23, new Color32(122, 120, 116, 215));
                DrawLine(tex, 8, 24, 33, 8, new Color32(156, 42, 44, 190));
                DrawLine(tex, 13, 22, 40, 17, new Color32(92, 26, 29, 145));
            });
        }

        private static Sprite MakeHitSparkSprite()
        {
            return PixelSprite("Wayfarer Hit Spark", 34, 30, tex =>
            {
                Clear(tex);
                DrawLine(tex, 17, 2, 17, 27, new Color32(236, 232, 220, 235));
                DrawLine(tex, 4, 15, 30, 15, new Color32(236, 232, 220, 235));
                DrawLine(tex, 7, 5, 27, 25, new Color32(145, 44, 45, 215));
                DrawLine(tex, 27, 5, 7, 25, new Color32(104, 101, 96, 205));
                FillRect(tex, 14, 12, 7, 7, new Color32(255, 249, 232, 245));
            });
        }

        private static Sprite MakeMarkerSprite(Color32 color)
        {
            return PixelSprite("Interaction Marker", 24, 24, tex =>
            {
                Clear(tex);
                FillRect(tex, 10, 2, 4, 20, color);
                FillRect(tex, 2, 10, 20, 4, color);
                FillRect(tex, 8, 8, 8, 8, new Color32(255, 255, 220, 240));
            });
        }

        private static Sprite PixelSprite(string name, int width, int height, System.Action<Texture2D> draw)
        {
            var tex = new Texture2D(width, height, TextureFormat.RGBA32, false);
            tex.name = name;
            tex.filterMode = FilterMode.Point;
            tex.wrapMode = TextureWrapMode.Clamp;
            draw(tex);
            tex.Apply();
            var sprite = Sprite.Create(tex, new Rect(0, 0, width, height), new Vector2(0.5f, 0f), PixelsPerUnit);
            sprite.name = name;
            return sprite;
        }

        private static void Fill(Texture2D tex, Color32 color)
        {
            for (var y = 0; y < tex.height; y++)
            {
                for (var x = 0; x < tex.width; x++)
                {
                    tex.SetPixel(x, y, color);
                }
            }
        }

        private static void Clear(Texture2D tex)
        {
            Fill(tex, new Color32(0, 0, 0, 0));
        }

        private static void FillRect(Texture2D tex, int x, int y, int width, int height, Color32 color)
        {
            for (var py = y; py < y + height; py++)
            {
                for (var px = x; px < x + width; px++)
                {
                    Set(tex, px, py, color);
                }
            }
        }

        private static void DrawLine(Texture2D tex, int x0, int y0, int x1, int y1, Color32 color)
        {
            var dx = Mathf.Abs(x1 - x0);
            var sx = x0 < x1 ? 1 : -1;
            var dy = -Mathf.Abs(y1 - y0);
            var sy = y0 < y1 ? 1 : -1;
            var err = dx + dy;

            while (true)
            {
                Set(tex, x0, y0, color);
                if (x0 == x1 && y0 == y1) break;
                var e2 = 2 * err;
                if (e2 >= dy)
                {
                    err += dy;
                    x0 += sx;
                }

                if (e2 <= dx)
                {
                    err += dx;
                    y0 += sy;
                }
            }
        }

        private static void Set(Texture2D tex, int x, int y, Color32 color)
        {
            if (x >= 0 && y >= 0 && x < tex.width && y < tex.height)
            {
                tex.SetPixel(x, y, color);
            }
        }

        private static Text UiText(string name, Transform parent, Vector2 position, Vector2 size, int fontSize, TextAnchor alignment)
        {
            var go = new GameObject(name);
            go.transform.SetParent(parent, false);
            var text = go.AddComponent<Text>();
            text.font = Resources.GetBuiltinResource<Font>("LegacyRuntime.ttf");
            if (text.font == null)
            {
                text.font = Resources.GetBuiltinResource<Font>("Arial.ttf");
            }

            text.fontSize = fontSize;
            text.alignment = alignment;
            text.horizontalOverflow = HorizontalWrapMode.Wrap;
            text.verticalOverflow = VerticalWrapMode.Truncate;
            text.rectTransform.anchoredPosition = position;
            text.rectTransform.sizeDelta = size;
            return text;
        }

        private static Image UiPanel(string name, Transform parent, Color color)
        {
            var go = new GameObject(name);
            go.transform.SetParent(parent, false);
            var image = go.AddComponent<Image>();
            image.color = color;
            return image;
        }

        private static void Anchor(RectTransform rect, Vector2 anchor, Vector2 pivot)
        {
            rect.anchorMin = anchor;
            rect.anchorMax = anchor;
            rect.pivot = pivot;
        }
    }

    public sealed class SceneTarget : MonoBehaviour
    {
        private System.Action action;
        private Vector3 baseScale;

        public string Hint { get; private set; }

        public void Setup(string hint, System.Action onComplete)
        {
            Hint = hint;
            action = onComplete;
            baseScale = transform.localScale;
        }

        public void Complete()
        {
            action?.Invoke();
        }

        public void SetFocused(bool focused)
        {
            var target = focused ? baseScale * 1.12f : baseScale;
            transform.localScale = Vector3.Lerp(transform.localScale, target, Time.deltaTime * 10f);
        }
    }

    internal enum PlayerAnim
    {
        Idle,
        Walk,
        Attack
    }

    public sealed class PulseMarker : MonoBehaviour
    {
        public Vector3 baseScale;

        private void Update()
        {
            transform.localScale = baseScale * (1f + Mathf.Sin(Time.time * 5f) * 0.08f);
        }
    }
}
