using System;
using System.Collections.Generic;
using UnityEngine;
using ElectronicsRepairTycoon.Data;
using ElectronicsRepairTycoon.Save;

namespace ElectronicsRepairTycoon.Managers
{
    /// <summary>
    /// Tracks hired employees, salary payout intervals, and workspace assignments.
    /// </summary>
    public class EmployeeManager : MonoBehaviour, ISaveable
    {
        public static EmployeeManager Instance { get; private set; }

        [Header("Hiring Candidates Pool")]
        [SerializeField] private List<EmployeeData> candidatesPool = new List<EmployeeData>();

        private List<EmployeeData> hiredEmployees = new List<EmployeeData>();
        
        // Maps Employee Id to assigned Bench GameObject/Id
        private Dictionary<string, string> assignments = new Dictionary<string, string>();

        public event Action OnEmployeesChanged;

        private void Awake()
        {
            if (Instance != null && Instance != this)
            {
                Destroy(gameObject);
                return;
            }
            Instance = this;
            DontDestroyOnLoad(gameObject);
        }

        public bool HireEmployee(EmployeeData employee)
        {
            if (employee == null || hiredEmployees.Contains(employee)) return false;

            hiredEmployees.Add(employee);
            if (MoneyManager.Instance != null)
            {
                MoneyManager.Instance.SetEmployeesCount(hiredEmployees.Count);
            }
            OnEmployeesChanged?.Invoke();
            Debug.Log($"Hired employee: {employee.employeeName}");
            return true;
        }

        public void FireEmployee(EmployeeData employee)
        {
            if (employee == null || !hiredEmployees.Contains(employee)) return;

            hiredEmployees.Remove(employee);
            assignments.Remove(employee.id);
            if (MoneyManager.Instance != null)
            {
                MoneyManager.Instance.SetEmployeesCount(hiredEmployees.Count);
            }
            OnEmployeesChanged?.Invoke();
            Debug.Log($"Fired employee: {employee.employeeName}");
        }

        public void AssignToBench(string employeeId, string benchId)
        {
            if (string.IsNullOrEmpty(employeeId)) return;

            // Remove prior assignment for this bench or employee
            string existingEmp = GetEmployeeAssignedToBench(benchId);
            if (!string.IsNullOrEmpty(existingEmp))
            {
                assignments.Remove(existingEmp);
            }

            assignments[employeeId] = benchId;
            OnEmployeesChanged?.Invoke();
        }

        public string GetEmployeeAssignedToBench(string benchId)
        {
            foreach (var pair in assignments)
            {
                if (pair.Value == benchId) return pair.Key;
            }
            return null;
        }

        public string GetBenchAssignedToEmployee(string employeeId)
        {
            if (assignments.TryGetValue(employeeId, out string benchId))
            {
                return benchId;
            }
            return null;
        }

        public List<EmployeeData> GetHiredEmployees() => hiredEmployees;
        public List<EmployeeData> GetCandidatesPool() => candidatesPool;

        public EmployeeData GetEmployeeById(string id)
        {
            var hired = hiredEmployees.Find(e => e.id == id);
            if (hired != null) return hired;
            return candidatesPool.Find(e => e.id == id);
        }

        #region ISaveable Implementation

        public void SaveState(SaveData saveData)
        {
            saveData.hiredEmployees.Clear();
            foreach (var emp in hiredEmployees)
            {
                saveData.hiredEmployees.Add(new EmployeeSaveState
                {
                    employeeId = emp.id,
                    employeeName = emp.employeeName,
                    level = emp.level,
                    assignedBenchId = GetBenchAssignedToEmployee(emp.id)
                });
            }
        }

        public void LoadState(SaveData saveData)
        {
            hiredEmployees.Clear();
            assignments.Clear();

            foreach (var eState in saveData.hiredEmployees)
            {
                EmployeeData data = candidatesPool.Find(candidate => candidate.id == eState.employeeId);
                if (data != null)
                {
                    hiredEmployees.Add(data);
                    if (!string.IsNullOrEmpty(eState.assignedBenchId))
                    {
                        assignments[data.id] = eState.assignedBenchId;
                    }
                }
            }

            if (MoneyManager.Instance != null)
            {
                MoneyManager.Instance.SetEmployeesCount(hiredEmployees.Count);
            }
            OnEmployeesChanged?.Invoke();
        }

        #endregion
    }
}
