using System;
using System.Collections.Generic;

namespace ElectronicsRepairTycoon.Systems.Exterior
{
    [Serializable]
    public class VehicleHeadlightLayout
    {
        public float px;
        public float py;
        public float pz;
        public float rx;
        public float ry;
        public float rz;
        public float scale;
    }

    [Serializable]
    public class VehicleLayoutEntry
    {
        public string model;
        public float x;
        public float y;
        public float z;
        public VehicleHeadlightLayout left;
        public VehicleHeadlightLayout right;
    }

    [Serializable]
    public class VehicleLayoutData
    {
        public List<VehicleLayoutEntry> vehicles = new List<VehicleLayoutEntry>();
    }
}
