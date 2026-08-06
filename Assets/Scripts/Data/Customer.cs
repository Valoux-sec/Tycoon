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

        // True while a cashier is processing this customer's intake at the counter.
        // Customers in intake do not lose patience (transient, not persisted).
        public bool isInIntake;

        // True once a cashier has completed this customer's intake; benches can only
        // claim customers whose intake is complete (when a cashier is hired).
        public bool isIntakeComplete;

        // True once the customer's device has been repaired and the customer is waiting
        // to pay at the counter (checkout). The checkout is done by a hired cashier, or
        // by the technician acting as cashier when none is hired. The customer is
        // removed (and the payout applied) only when the checkout completes.
        public bool isCheckoutPending;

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
