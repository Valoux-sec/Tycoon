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
        public float satisfaction = 1.0f; // from 0.0 to 1.0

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
            this.deviceDataIds = new List<string>();
        }
    }
}
