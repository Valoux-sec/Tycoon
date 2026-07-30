using UnityEngine;
using UnityEngine.Rendering.Universal;
using ElectronicsRepairTycoon.Buildings;
using ElectronicsRepairTycoon.Utils;

namespace ElectronicsRepairTycoon.Systems
{
    public class IsometricSetup : MonoBehaviour
    {
        [Header("Camera")]
        [SerializeField] private float orthoSize = 7.5f;
        [SerializeField] private float tiltAngle = 35f;
        [SerializeField] private float rotateAngle = -45f;

        private void Start()
        {
            SetupCamera();
            SetupLighting();
            ConvertTo3DPositions();
            Create3DEnvironment();
        }

        public void SetupCamera()
        {
            var cam = Camera.main;
            if (cam == null) return;

            cam.orthographic = true;
            cam.orthographicSize = orthoSize;
            cam.transform.rotation = Quaternion.Euler(tiltAngle, rotateAngle, 0);
            cam.transform.position = new Vector3(0, 10, 0);
            cam.nearClipPlane = 0.1f;
            cam.farClipPlane = 50f;

            var camData = cam.GetComponent<UniversalAdditionalCameraData>();
            if (camData == null)
                camData = cam.gameObject.AddComponent<UniversalAdditionalCameraData>();
            camData.renderShadows = true;
            camData.antialiasing = UnityEngine.Rendering.Universal.AntialiasingMode.SubpixelMorphologicalAntiAliasing;
            camData.antialiasingQuality = UnityEngine.Rendering.Universal.AntialiasingQuality.Low;

            if (cam.GetComponent<CameraController>() == null)
                cam.gameObject.AddComponent<CameraController>();
        }

        public void SetupLighting()
        {
            var main = FindAnyObjectByType<Light>();
            if (main != null)
            {
                main.type = LightType.Directional;
                main.transform.rotation = Quaternion.Euler(45, -45, 0);
                main.intensity = 1.4f;
                main.color = new Color(1f, 0.957f, 0.839f);
                main.shadows = LightShadows.Soft;
                main.shadowStrength = 0.7f;
            }

            var fill = new GameObject("FillLight");
            fill.transform.SetParent(transform);
            var fillLight = fill.AddComponent<Light>();
            fillLight.type = LightType.Directional;
            fillLight.transform.rotation = Quaternion.Euler(20, 135, 0);
            fillLight.intensity = 0.5f;
            fillLight.color = new Color(0.6f, 0.7f, 1f);
            fillLight.shadows = LightShadows.None;

            RenderSettings.ambientMode = UnityEngine.Rendering.AmbientMode.Flat;
            RenderSettings.ambientLight = new Color(0.25f, 0.27f, 0.3f);
        }

        private void ConvertTo3DPositions()
        {
            MoveObject("Floor", Vector3.zero, new Vector3(14, 1, 8));
            MoveObject("LeftWall", new Vector3(-7.2f, 1.5f, 0), new Vector3(0.4f, 3f, 8.4f));
            MoveObject("RightWall", new Vector3(7.2f, 1.5f, 0), new Vector3(0.4f, 3f, 8.4f));
            MoveObject("TopWall", new Vector3(0, 1.5f, 4.2f), new Vector3(14.8f, 3f, 0.4f));
            MoveObject("BottomWall", new Vector3(0, 1.5f, -4.2f), new Vector3(14.8f, 3f, 0.4f));

            MoveObject("EntranceDoor", new Vector3(0, 1.1f, -4.2f), new Vector3(1.2f, 2.2f, 0.12f));
            MoveObject("ExitDoor", new Vector3(0, 1.1f, 4.2f), new Vector3(1.2f, 2.2f, 0.12f));

            MoveObject("CounterDesk", new Vector3(-3, 0.4f, 1), new Vector3(2.5f, 0.8f, 1f));
            MoveObject("CashRegister", new Vector3(-3, 0.9f, 1.3f), new Vector3(0.8f, 0.5f, 0.7f));
            MoveObject("RepairBenchVisual", new Vector3(4, 0.4f, 0.8f), new Vector3(3f, 0.8f, 1.2f));
            MoveObject("DeviceShelf", new Vector3(4, 1.5f, 2.5f), new Vector3(3f, 0.6f, 0.4f));

            MoveObject("Seat_1", new Vector3(-4.5f, 0.2f, -2), new Vector3(1, 0.5f, 1));
            MoveObject("Seat_2", new Vector3(-3, 0.2f, -2), new Vector3(1, 0.5f, 1));
            MoveObject("Seat_3", new Vector3(-1.5f, 0.2f, -2), new Vector3(1, 0.5f, 1));

            MoveObject("Plant_1", new Vector3(6, 0, -3), Vector3.one);
            MoveObject("Plant_2", new Vector3(-6, 0, 3.2f), Vector3.one);
            MoveObject("Rug", new Vector3(-1, 0.02f, -2), new Vector3(3, 0.04f, 2));
        }

        private void MoveObject(string name, Vector3 position, Vector3 scale)
        {
            var go = GameObject.Find(name);
            if (go == null) return;
            go.transform.position = position;
            go.transform.localScale = scale;

            var sr = go.GetComponent<SpriteRenderer>();
            if (sr != null) sr.enabled = false;
        }

        public void Create3DEnvironment()
        {
            var layout = FindAnyObjectByType<WorkshopLayout>();
            if (layout != null)
            {
                MoveWaypoint(layout.entrancePoint, new Vector3(0, 0, -4.2f));
                MoveWaypoint(layout.counterPoint, new Vector3(-3, 0, 0.2f));
                MoveWaypoint(layout.exitPoint, new Vector3(0, 0, 4.2f));
                MoveWaypoint(layout.repairBenchPoint, new Vector3(2.2f, 0, 0.2f));

                if (layout.waitingSeats != null && layout.waitingSeats.Length >= 3)
                {
                    MoveWaypoint(layout.waitingSeats[0], new Vector3(-4.5f, 0, -2));
                    MoveWaypoint(layout.waitingSeats[1], new Vector3(-3, 0, -2));
                    MoveWaypoint(layout.waitingSeats[2], new Vector3(-1.5f, 0, -2));
                }
            }

            CreateFloor();
            CreateWalls();
            CreateFurniture();
            CreateExtraDecor();
            InitEffects();
        }

        private void CreateExtraDecor()
        {
            PlaceDecor(ModelGenerator.CreateToolbox(), new Vector3(5.5f, 0.07f, 1.5f));
            PlaceDecor(ModelGenerator.CreateBox(), new Vector3(5.8f, 0.1f, 2.2f));
            PlaceDecor(ModelGenerator.CreateBox(), new Vector3(5.5f, 0.3f, 2.0f));
            PlaceDecor(ModelGenerator.CreateTrash(), new Vector3(6.5f, 0.1f, 0));
            PlaceDecor(ModelGenerator.CreateLamp(), new Vector3(0, 0, 3.5f));
            PlaceDecor(ModelGenerator.CreateLamp(), new Vector3(0, 0, -3.5f));
            PlaceDecor(ModelGenerator.CreateMonitor(), new Vector3(-3.2f, 0.4f, 1.5f));
            PlaceDecor(ModelGenerator.CreateScrewdriver(), new Vector3(3.5f, 0.4f, 0.5f));
            PlaceDecor(ModelGenerator.CreateScrewdriver(), new Vector3(4.5f, 0.4f, 1.0f));
        }

        private void PlaceDecor(GameObject obj, Vector3 position)
        {
            obj.transform.position = position;
            obj.transform.SetParent(transform);
        }

        private void InitEffects()
        {
            if (FindAnyObjectByType<WorkshopEffects>() == null)
            {
                var fx = new GameObject("WorkshopEffects");
                fx.AddComponent<WorkshopEffects>();
            }
        }

        private void MoveWaypoint(Transform t, Vector3 pos)
        {
            if (t != null) t.position = pos;
        }

        private void CreateFloor()
        {
            RemoveExistingMesh("Floor");
            var floor = GameObject.CreatePrimitive(PrimitiveType.Cube);
            floor.name = "Floor3D";
            floor.transform.position = new Vector3(0, -0.05f, 0);
            floor.transform.localScale = new Vector3(14.2f, 0.1f, 8.2f);
            var mat = new Material(Shader.Find("Universal Render Pipeline/Lit"));
            mat.color = new Color(0.2f, 0.2f, 0.22f);
            mat.SetFloat("_Smoothness", 0.3f);
            floor.GetComponent<MeshRenderer>().material = mat;

            var grid = GameObject.CreatePrimitive(PrimitiveType.Quad);
            grid.name = "FloorGrid";
            grid.transform.position = new Vector3(0, 0.01f, 0);
            grid.transform.localScale = new Vector3(14, 8, 1);
            grid.transform.rotation = Quaternion.Euler(90, 0, 0);
            var gridMat = new Material(Shader.Find("Universal Render Pipeline/Lit"));
            gridMat.color = new Color(0.15f, 0.15f, 0.17f);
            gridMat.mainTextureScale = new Vector2(14, 8);
            grid.GetComponent<MeshRenderer>().material = gridMat;
        }

        private void CreateWalls()
        {
            float h = 3f, t = 0.3f;
            CreateWallBox("Wall_Left", new Vector3(-7.2f, h * 0.5f, 0), new Vector3(t, h, 8.4f));
            CreateWallBox("Wall_Right", new Vector3(7.2f, h * 0.5f, 0), new Vector3(t, h, 8.4f));
            CreateWallBox("Wall_Top", new Vector3(0, h * 0.5f, 4.2f), new Vector3(14.4f, h, t));
            CreateWallBox("Wall_Bottom", new Vector3(0, h * 0.5f, -4.2f), new Vector3(14.4f, h, t));

            CreateWallBox("Baseboard_Left", new Vector3(-7.2f, 0.08f, 0), new Vector3(t + 0.05f, 0.15f, 8.4f + 0.1f));
            CreateWallBox("Baseboard_Right", new Vector3(7.2f, 0.08f, 0), new Vector3(t + 0.05f, 0.15f, 8.4f + 0.1f));
            CreateWallBox("Baseboard_Top", new Vector3(0, 0.08f, 4.2f), new Vector3(14.4f + 0.1f, 0.15f, t + 0.05f));
            CreateWallBox("Baseboard_Bottom", new Vector3(0, 0.08f, -4.2f), new Vector3(14.4f + 0.1f, 0.15f, t + 0.05f));
        }

        private void CreateWallBox(string name, Vector3 pos, Vector3 scale)
        {
            var wall = GameObject.CreatePrimitive(PrimitiveType.Cube);
            wall.name = name;
            wall.transform.position = pos;
            wall.transform.localScale = scale;
            var mat = new Material(Shader.Find("Universal Render Pipeline/Lit"));
            mat.color = name.StartsWith("Baseboard") ? new Color(0.15f, 0.15f, 0.17f) : new Color(0.27f, 0.26f, 0.25f);
            mat.SetFloat("_Smoothness", 0.2f);
            wall.GetComponent<MeshRenderer>().material = mat;

            if (name == "Wall_Bottom")
            {
                mat.EnableKeyword("_SURFACE_TYPE_TRANSPARENT");
                mat.SetFloat("_Surface", 1f);
                mat.SetInt("_Blend", 0);
                mat.SetInt("_SrcBlend", (int)UnityEngine.Rendering.BlendMode.SrcAlpha);
                mat.SetInt("_DstBlend", (int)UnityEngine.Rendering.BlendMode.OneMinusSrcAlpha);
                mat.SetInt("_ZWrite", 0);
                mat.renderQueue = 3000;
                mat.color = new Color(0.27f, 0.26f, 0.25f, 0.4f);
            }

            if (!name.StartsWith("Baseboard"))
            {
                wall.AddComponent<OccludableObject>();
            }
        }

        private void RemoveExistingMesh(string name)
        {
            var go = GameObject.Find(name);
            if (go == null) return;
            var mr = go.GetComponent<MeshRenderer>();
            if (mr != null) Destroy(mr);
            var mf = go.GetComponent<MeshFilter>();
            if (mf != null) Destroy(mf);
        }

        private void CreateFurniture()
        {
            CreateBench();
            CreateCounter();
            CreateShelves();
            CreateRegister();
            CreateSeats();
            CreateDecorations();
        }

        private void CreateBench()
        {
            var parent = GameObject.Find("RepairBenchVisual");
            if (parent == null) return;

            var bench = new GameObject("BenchModel");
            bench.transform.SetParent(parent.transform);
            bench.transform.localPosition = Vector3.zero;

            var top = GameObject.CreatePrimitive(PrimitiveType.Cube);
            top.transform.SetParent(bench.transform);
            top.transform.localPosition = new Vector3(0, 0.35f, 0);
            top.transform.localScale = new Vector3(2.8f, 0.1f, 1f);
            var mat1 = new Material(Shader.Find("Universal Render Pipeline/Lit"));
            mat1.color = new Color(0.4f, 0.47f, 0.55f);
            mat1.SetFloat("_Smoothness", 0.6f);
            top.GetComponent<MeshRenderer>().material = mat1;

            var body = GameObject.CreatePrimitive(PrimitiveType.Cube);
            body.transform.SetParent(bench.transform);
            body.transform.localPosition = new Vector3(0, 0.15f, 0);
            body.transform.localScale = new Vector3(2.6f, 0.2f, 0.9f);
            var mat2 = new Material(Shader.Find("Universal Render Pipeline/Lit"));
            mat2.color = new Color(0.3f, 0.37f, 0.45f);
            mat2.SetFloat("_Smoothness", 0.4f);
            body.GetComponent<MeshRenderer>().material = mat2;

            var legs = GameObject.CreatePrimitive(PrimitiveType.Cube);
            legs.transform.SetParent(bench.transform);
            legs.transform.localPosition = new Vector3(0, 0.05f, 0);
            legs.transform.localScale = new Vector3(2.7f, 0.08f, 0.95f);
            var mat3 = new Material(Shader.Find("Universal Render Pipeline/Lit"));
            mat3.color = new Color(0.2f, 0.2f, 0.22f);
            legs.GetComponent<MeshRenderer>().material = mat3;

            var deviceIcon = new GameObject("ActiveDeviceIcon");
            deviceIcon.transform.SetParent(parent.transform);
            deviceIcon.transform.localPosition = new Vector3(0, 0.45f, 0);
        }

        private void CreateCounter()
        {
            var parent = GameObject.Find("CounterDesk");
            if (parent == null) return;

            var counter = new GameObject("CounterModel");
            counter.transform.SetParent(parent.transform);
            counter.transform.localPosition = Vector3.zero;

            var top = GameObject.CreatePrimitive(PrimitiveType.Cube);
            top.transform.SetParent(counter.transform);
            top.transform.localPosition = new Vector3(0, 0.35f, 0);
            top.transform.localScale = new Vector3(2.3f, 0.08f, 0.9f);
            var mat1 = new Material(Shader.Find("Universal Render Pipeline/Lit"));
            mat1.color = new Color(0.55f, 0.4f, 0.27f);
            mat1.SetFloat("_Smoothness", 0.5f);
            top.GetComponent<MeshRenderer>().material = mat1;

            var front = GameObject.CreatePrimitive(PrimitiveType.Cube);
            front.transform.SetParent(counter.transform);
            front.transform.localPosition = new Vector3(0, 0.18f, 0.4f);
            front.transform.localScale = new Vector3(2.1f, 0.28f, 0.06f);
            var mat2 = new Material(Shader.Find("Universal Render Pipeline/Lit"));
            mat2.color = new Color(0.38f, 0.28f, 0.18f);
            mat2.SetFloat("_Smoothness", 0.3f);
            front.GetComponent<MeshRenderer>().material = mat2;
        }

        private void CreateShelves()
        {
            var parent = GameObject.Find("DeviceShelf");
            if (parent == null) return;

            parent.AddComponent<OccludableObject>();

            var shelf = new GameObject("ShelfModel");
            shelf.transform.SetParent(parent.transform);
            shelf.transform.localPosition = new Vector3(0, 0.3f, 0);

            for (int i = 0; i < 3; i++)
            {
                var plank = GameObject.CreatePrimitive(PrimitiveType.Cube);
                plank.transform.SetParent(shelf.transform);
                plank.transform.localPosition = new Vector3(0, i * 0.25f, 0);
                plank.transform.localScale = new Vector3(2.6f, 0.04f, 0.35f);
                var mat = new Material(Shader.Find("Universal Render Pipeline/Lit"));
                mat.color = new Color(0.42f, 0.33f, 0.2f);
                mat.SetFloat("_Smoothness", 0.4f);
                plank.GetComponent<MeshRenderer>().material = mat;
            }

            for (int s = -1; s <= 1; s += 2)
            {
                var side = GameObject.CreatePrimitive(PrimitiveType.Cube);
                side.transform.SetParent(shelf.transform);
                side.transform.localPosition = new Vector3(s * 1.3f, 0.25f, 0);
                side.transform.localScale = new Vector3(0.04f, 0.52f, 0.4f);
                var mat = new Material(Shader.Find("Universal Render Pipeline/Lit"));
                mat.color = new Color(0.35f, 0.28f, 0.18f);
                side.GetComponent<MeshRenderer>().material = mat;
            }
        }

        private void CreateRegister()
        {
            var parent = GameObject.Find("CashRegister");
            if (parent == null) return;

            var reg = GameObject.CreatePrimitive(PrimitiveType.Cube);
            reg.transform.SetParent(parent.transform);
            reg.transform.localPosition = new Vector3(0, 0.25f, 0);
            reg.transform.localScale = new Vector3(0.7f, 0.4f, 0.6f);
            var mat = new Material(Shader.Find("Universal Render Pipeline/Lit"));
            mat.color = new Color(0.18f, 0.18f, 0.2f);
            mat.SetFloat("_Smoothness", 0.5f);
            reg.GetComponent<MeshRenderer>().material = mat;

            var screen = GameObject.CreatePrimitive(PrimitiveType.Cube);
            screen.transform.SetParent(parent.transform);
            screen.transform.localPosition = new Vector3(0, 0.42f, -0.25f);
            screen.transform.localScale = new Vector3(0.4f, 0.22f, 0.04f);
            var screenMat = new Material(Shader.Find("Universal Render Pipeline/Lit"));
            screenMat.color = new Color(0.2f, 0.5f, 0.9f);
            screenMat.SetFloat("_Smoothness", 0.8f);
            screen.GetComponent<MeshRenderer>().material = screenMat;
        }

        private void CreateSeats()
        {
            for (int i = 1; i <= 3; i++)
            {
                var go = GameObject.Find($"Seat_{i}");
                if (go == null) continue;
                var seat = ModelGenerator.CreateChair(0.5f);
                seat.transform.SetParent(go.transform);
                seat.transform.localPosition = Vector3.zero;
                seat.transform.localScale = Vector3.one;
            }
        }

        private void CreateDecorations()
        {
            for (int i = 1; i <= 2; i++)
            {
                var go = GameObject.Find($"Plant_{i}");
                if (go == null) continue;
                var plant = ModelGenerator.CreatePlant(i == 1 ? 1.2f : 0.8f);
                plant.transform.SetParent(go.transform);
                plant.transform.localPosition = Vector3.zero;
            }
        }
    }
}
