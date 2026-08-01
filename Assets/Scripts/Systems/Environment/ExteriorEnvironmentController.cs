using UnityEngine;
using ElectronicsRepairTycoon.Utils;

namespace ElectronicsRepairTycoon.Systems.Exterior
{
    public sealed class ExteriorEnvironmentController : MonoBehaviour
    {
        private const string RootName = "ExteriorVisualEnvironment";
        private const float RoadMinX = -10.5f;
        private const float RoadMaxX = 10.5f;

        private Transform visualRoot;

        public void EnsureBuilt()
        {
            if (visualRoot != null) return;

            visualRoot = transform.Find(RootName);
            if (visualRoot != null) return;

            var root = new GameObject(RootName);
            root.transform.SetParent(transform, false);
            visualRoot = root.transform;

            BuildGroundAndRoad();
            BuildAnnexBuildings();
            BuildStreetFurniture();
            BuildTraffic();
            BuildPedestrians();
        }

        private void BuildGroundAndRoad()
        {
            CreateCube("ExteriorGround", new Vector3(0f, -0.12f, -6.5f), new Vector3(22f, 0.12f, 7.2f), new Color(0.34f, 0.40f, 0.35f));
            CreateCube("Road", new Vector3(0f, 0.005f, -6.45f), new Vector3(22f, 0.04f, 2.75f), new Color(0.10f, 0.12f, 0.14f));
            CreateCube("InnerSidewalk", new Vector3(0f, 0.04f, -4.85f), new Vector3(22f, 0.08f, 0.55f), new Color(0.57f, 0.58f, 0.56f));
            CreateCube("OuterSidewalk", new Vector3(0f, 0.04f, -8.05f), new Vector3(22f, 0.08f, 0.55f), new Color(0.52f, 0.54f, 0.52f));

            var laneMaterial = ModelGenerator.NewMat(new Color(0.86f, 0.76f, 0.32f), 0f);
            for (int i = -4; i <= 4; i++)
                CreateCube("LaneMark_" + i, new Vector3(i * 2.1f, 0.032f, -6.45f), new Vector3(1.0f, 0.012f, 0.045f), laneMaterial);

            var crossingMaterial = ModelGenerator.NewMat(new Color(0.88f, 0.89f, 0.84f), 0f);
            for (int i = -3; i <= 3; i++)
                CreateCube("Crossing_" + i, new Vector3(i * 0.42f, 0.032f, -6.45f), new Vector3(0.22f, 0.012f, 2.2f), crossingMaterial);
        }

        private void BuildAnnexBuildings()
        {
            CreateAnnexBuilding("Annex_Cafe", new Vector3(-5.4f, 0f, -8.85f), new Color(0.66f, 0.30f, 0.20f), new Color(0.93f, 0.72f, 0.38f));
            CreateAnnexBuilding("Annex_Bookshop", new Vector3(5.3f, 0f, -8.85f), new Color(0.22f, 0.39f, 0.56f), new Color(0.86f, 0.80f, 0.58f));
        }

        private void CreateAnnexBuilding(string name, Vector3 position, Color facadeColor, Color accentColor)
        {
            var building = new GameObject(name);
            building.transform.SetParent(visualRoot, false);
            building.transform.position = position;

            CreateCube("Facade", building.transform, new Vector3(0f, 1.3f, 0f), new Vector3(4.1f, 2.6f, 1.0f), facadeColor);
            CreateCube("Roof", building.transform, new Vector3(0f, 2.75f, 0f), new Vector3(4.45f, 0.25f, 1.25f), accentColor);
            CreateCube("Sign", building.transform, new Vector3(0f, 2.15f, -0.54f), new Vector3(1.65f, 0.42f, 0.06f), accentColor);
            CreateCube("Door", building.transform, new Vector3(0f, 0.72f, -0.54f), new Vector3(0.62f, 1.35f, 0.06f), new Color(0.13f, 0.16f, 0.18f));

            for (int side = -1; side <= 1; side += 2)
            {
                CreateCube("Window_" + side, building.transform, new Vector3(side * 1.25f, 1.32f, -0.54f), new Vector3(0.82f, 0.65f, 0.06f), new Color(0.24f, 0.58f, 0.72f));
                CreateCube("WindowFrame_" + side, building.transform, new Vector3(side * 1.25f, 1.32f, -0.58f), new Vector3(0.9f, 0.08f, 0.03f), accentColor);
            }
        }

        private void BuildStreetFurniture()
        {
            for (int i = -1; i <= 1; i += 2)
            {
                float x = i * 3.1f;
                CreateCube("LampPost_" + i, new Vector3(x, 0.9f, -4.98f), new Vector3(0.10f, 1.75f, 0.10f), new Color(0.16f, 0.18f, 0.20f));
                CreateCube("LampHead_" + i, new Vector3(x, 1.85f, -4.98f), new Vector3(0.42f, 0.12f, 0.22f), new Color(0.86f, 0.76f, 0.44f));
                CreateCube("LampBase_" + i, new Vector3(x, 0.10f, -4.98f), new Vector3(0.34f, 0.12f, 0.34f), new Color(0.12f, 0.14f, 0.16f));
            }

            CreateCube("BenchSeat", new Vector3(-2.25f, 0.28f, -4.93f), new Vector3(1.35f, 0.12f, 0.38f), new Color(0.42f, 0.24f, 0.13f));
            CreateCube("BenchBack", new Vector3(-2.25f, 0.62f, -5.08f), new Vector3(1.35f, 0.48f, 0.10f), new Color(0.36f, 0.21f, 0.12f));
            for (int i = -1; i <= 1; i += 2)
                CreateCube("BenchLeg_" + i, new Vector3(-2.25f + i * 0.48f, 0.13f, -4.93f), new Vector3(0.10f, 0.28f, 0.10f), new Color(0.15f, 0.17f, 0.18f));
        }

        private void BuildTraffic()
        {
            CreateVehicle("Car_Blue", new Vector3(-7.4f, 0.20f, -5.85f), new Color(0.12f, 0.36f, 0.72f), 1, 1.35f);
            CreateVehicle("Car_Yellow", new Vector3(1.8f, 0.20f, -5.85f), new Color(0.85f, 0.57f, 0.12f), 1, 1.05f);
            CreateVehicle("Car_Red", new Vector3(6.8f, 0.20f, -7.05f), new Color(0.72f, 0.16f, 0.15f), -1, 1.20f);
            CreateVehicle("Car_Green", new Vector3(-2.3f, 0.20f, -7.05f), new Color(0.16f, 0.50f, 0.29f), -1, 0.95f);
        }

        private void CreateVehicle(string name, Vector3 position, Color bodyColor, int direction, float speed)
        {
            var vehicle = new GameObject(name);
            vehicle.transform.SetParent(visualRoot, false);
            vehicle.transform.position = position;
            vehicle.transform.localScale = new Vector3(direction, 1f, 1f);

            CreateCube("Body", vehicle.transform, new Vector3(0f, 0.20f, 0f), new Vector3(1.55f, 0.28f, 0.72f), bodyColor);
            CreateCube("Cabin", vehicle.transform, new Vector3(-0.08f, 0.46f, 0f), new Vector3(0.78f, 0.28f, 0.58f), Color.Lerp(bodyColor, Color.white, 0.24f));
            CreateCube("Window", vehicle.transform, new Vector3(-0.08f, 0.47f, -0.30f), new Vector3(0.56f, 0.16f, 0.025f), new Color(0.10f, 0.22f, 0.28f));
            CreateCube("FrontBumper", vehicle.transform, new Vector3(0.79f, 0.18f, 0f), new Vector3(0.08f, 0.10f, 0.76f), new Color(0.12f, 0.13f, 0.15f));
            CreateCube("RearBumper", vehicle.transform, new Vector3(-0.79f, 0.18f, 0f), new Vector3(0.08f, 0.10f, 0.76f), new Color(0.12f, 0.13f, 0.15f));
            CreateCube("LightFront", vehicle.transform, new Vector3(0.84f, 0.25f, -0.24f), new Vector3(0.025f, 0.08f, 0.12f), new Color(1f, 0.86f, 0.45f));
            CreateCube("LightRear", vehicle.transform, new Vector3(-0.84f, 0.25f, -0.24f), new Vector3(0.025f, 0.08f, 0.12f), new Color(0.85f, 0.12f, 0.10f));

            var mover = vehicle.AddComponent<ExteriorTrafficVehicle>();
            mover.Configure(speed, direction, RoadMinX, RoadMaxX);
        }

        private void BuildPedestrians()
        {
            CreatePedestrian("Pedestrian_A", new Vector3(-8.8f, 0f, -4.55f), new Color(0.20f, 0.42f, 0.68f), 1, 0.72f, 0f);
            CreatePedestrian("Pedestrian_B", new Vector3(3.4f, 0f, -4.55f), new Color(0.68f, 0.25f, 0.23f), -1, 0.62f, 1.8f);
            CreatePedestrian("Pedestrian_C", new Vector3(7.8f, 0f, -7.72f), new Color(0.27f, 0.53f, 0.31f), -1, 0.78f, 3.1f);
        }

        private void CreatePedestrian(string name, Vector3 position, Color shirtColor, int direction, float speed, float phase)
        {
            var pedestrian = new GameObject(name);
            pedestrian.transform.SetParent(visualRoot, false);
            pedestrian.transform.position = position;
            pedestrian.transform.localScale = new Vector3(direction, 1f, 1f);

            CreateCube("LegL", pedestrian.transform, new Vector3(-0.10f, 0.18f, 0f), new Vector3(0.12f, 0.36f, 0.12f), new Color(0.16f, 0.18f, 0.24f));
            CreateCube("LegR", pedestrian.transform, new Vector3(0.10f, 0.18f, 0f), new Vector3(0.12f, 0.36f, 0.12f), new Color(0.16f, 0.18f, 0.24f));
            CreateCube("Body", pedestrian.transform, new Vector3(0f, 0.64f, 0f), new Vector3(0.38f, 0.52f, 0.22f), shirtColor);
            CreateCube("ArmL", pedestrian.transform, new Vector3(-0.27f, 0.59f, 0f), new Vector3(0.10f, 0.40f, 0.12f), shirtColor);
            CreateCube("ArmR", pedestrian.transform, new Vector3(0.27f, 0.59f, 0f), new Vector3(0.10f, 0.40f, 0.12f), shirtColor);
            CreateCube("Head", pedestrian.transform, new Vector3(0f, 1.12f, 0f), new Vector3(0.32f, 0.32f, 0.28f), new Color(0.87f, 0.68f, 0.49f));
            CreateCube("Hair", pedestrian.transform, new Vector3(0f, 1.31f, -0.02f), new Vector3(0.34f, 0.10f, 0.30f), new Color(0.20f, 0.14f, 0.10f));

            var mover = pedestrian.AddComponent<ExteriorPedestrian>();
            mover.Configure(speed, direction, RoadMinX, RoadMaxX, phase);
        }

        private GameObject CreateCube(string name, Vector3 position, Vector3 scale, Color color)
        {
            return CreateCube(name, visualRoot, position, scale, color);
        }

        private GameObject CreateCube(string name, Transform parent, Vector3 localPosition, Vector3 scale, Color color)
        {
            var cube = GameObject.CreatePrimitive(PrimitiveType.Cube);
            cube.name = name;
            cube.transform.SetParent(parent, false);
            cube.transform.localPosition = localPosition;
            cube.transform.localScale = scale;
            cube.GetComponent<MeshRenderer>().material = ModelGenerator.NewMat(color, 0f);
            var collider = cube.GetComponent<Collider>();
            if (collider != null)
                Destroy(collider);
            return cube;
        }

        private GameObject CreateCube(string name, Vector3 position, Vector3 scale, Material material)
        {
            var cube = GameObject.CreatePrimitive(PrimitiveType.Cube);
            cube.name = name;
            cube.transform.SetParent(visualRoot, false);
            cube.transform.position = position;
            cube.transform.localScale = scale;
            cube.GetComponent<MeshRenderer>().material = material;
            var collider = cube.GetComponent<Collider>();
            if (collider != null)
                Destroy(collider);
            return cube;
        }
    }
}
