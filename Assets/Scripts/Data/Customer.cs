using System;
using System.Collections.Generic;
using UnityEngine;

namespace ElectronicsRepairTycoon.Data
{
    [Serializable]
    public class Customer
    {
        public string id;
        public string customerName;
        public bool isFemale;
        public int level;
        public float maxPatience = 60f;
        public float currentPatience = 60f;
        public float satisfaction = 1.0f;
        public string segmentId;
        public float budgetMultiplier = 1f;
        public float patienceMultiplier = 1f;
        public float reputationRewardMultiplier = 1f;

        // Device IDs they brought for repair
        public List<string> deviceDataIds = new List<string>();

        // Constructor for dynamic generation
        public Customer(string id, string name, int lvl, float patience)
            : this(id, name, lvl, patience, false)
        {
        }

        public Customer(string id, string name, int lvl, float patience, bool isFemale)
        {
            this.id = id;
            this.customerName = name;
            this.isFemale = isFemale;
            this.level = lvl;
            this.maxPatience = patience;
            this.currentPatience = patience;
            this.satisfaction = 1.0f;
            this.segmentId = "segment_individuals";
            this.budgetMultiplier = 1f;
            this.patienceMultiplier = 1f;
            this.reputationRewardMultiplier = 1f;
            this.deviceDataIds = new List<string>();
        }
    }
}
