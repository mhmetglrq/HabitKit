//
//  HabitEntity+Mapper.swift
//  HabitKit
//
//  Created by Mehmet Güler on 12.11.2026.
//

import Foundation

extension HabitEntity {
    
    convenience init(from habit: Habit){
        self.init(id: habit.id,
                  name: habit.name,
                  details: habit.details,
                  icon: habit.icon,
                  colorRaw: habit.color.rawValue ,
                  createdAt: habit.createdAt,
                  completions: Array(habit.completions))
    }
    
    func update(from habit: Habit) {
        name = habit.name
        details = habit.details
        icon = habit.icon
        colorRaw = habit.color.rawValue
        completionDates = Array(habit.completions)
    }
    
    func toDomain() -> Habit {
        Habit(id: id,
              name: name,
              details: details,
              icon: icon,
              color: HabitColor(rawValue: self.colorRaw) ?? .blue,
              createdAt: self.createdAt,
              completions: Set(completionDates)
        )
    }
}
