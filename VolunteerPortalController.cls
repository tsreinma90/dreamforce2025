public with sharing class VolunteerPortalController {
    
    // ---- DTOs (only Id & Name; include parent Ids as requested) ----
    public class InitiativeDTO {
        @AuraEnabled public Id id;
        @AuraEnabled public String name;
        @AuraEnabled public Date startDate;
        @AuraEnabled public Date endDate;
    }
    public class PositionDTO {
        @AuraEnabled public Id id;
        @AuraEnabled public String name;
        @AuraEnabled public Id volunteerInitiativeId;
    }
    public class ShiftDTO {
        @AuraEnabled public Id id;
        @AuraEnabled public String name;
        @AuraEnabled public Id jobPositionId;
        
        @AuraEnabled public Date startDate;
        @AuraEnabled public Date endDate;
        @AuraEnabled public Time startTime;
        @AuraEnabled public Time endTime;
        @AuraEnabled public Integer maximumAttendeesCount;
        @AuraEnabled public Integer remainingCapacity;
        @AuraEnabled public String timeZone;
    }
    
    // ---- READ ----
    @AuraEnabled(cacheable=true)
    public static List<InitiativeDTO> getInitiatives() {
        List<InitiativeDTO> out = new List<InitiativeDTO>();
        for (VolunteerInitiative vi : [
            SELECT Id, Name, StartDate, EndDate      // NEW
            FROM VolunteerInitiative
            ORDER BY StartDate, Name                 // nicer ordering
            LIMIT 500
        ]) {
            InitiativeDTO d = new InitiativeDTO();
            d.id = vi.Id; d.name = vi.Name;
            d.startDate = vi.StartDate;              // NEW
            d.endDate = vi.EndDate;                  // NEW
            out.add(d);
        }
        return out;
    }
    
    
    @AuraEnabled(cacheable=true)
    public static List<PositionDTO> getPositions(Id volunteerInitiativeId) {
        if (volunteerInitiativeId == null) return new List<PositionDTO>();
        List<PositionDTO> out = new List<PositionDTO>();
        for (JobPosition jp : [
            SELECT Id, Name, VolunteerInitiativeId
            FROM JobPosition
            WHERE VolunteerInitiativeId = :volunteerInitiativeId
            ORDER BY Name
            LIMIT 500
        ]) {
            PositionDTO d = new PositionDTO();
            d.id = jp.Id; d.name = jp.Name; d.volunteerInitiativeId = jp.VolunteerInitiativeId;
            out.add(d);
        }
        return out;
    }
    
    @AuraEnabled(cacheable=true)
    public static List<ShiftDTO> getShifts(Id jobPositionId) {
        if (jobPositionId == null) return new List<ShiftDTO>();
        List<ShiftDTO> out = new List<ShiftDTO>();
        for (JobPositionShift s : [
        SELECT Id, Name, JobPositionId,
               StartDate, EndDate, StartTime, EndTime,
               MaximumAttendeesCount, RemainingCapacity
        FROM JobPositionShift
        WHERE JobPositionId = :jobPositionId
        ORDER BY StartDate, StartTime
        LIMIT 500
    ]) {
            ShiftDTO d = new ShiftDTO();
            d.id = s.Id;
            d.name = s.Name;
            d.jobPositionId = s.JobPositionId;
            d.startDate = s.StartDate;
            d.endDate = s.EndDate;
            d.startTime = s.StartTime;
            d.endTime = s.EndTime;
            d.maximumAttendeesCount = s.MaximumAttendeesCount;
            d.remainingCapacity = s.RemainingCapacity;
            out.add(d);
        }
        return out;
    }
    
    // ---- SIGN UP (stub) ----
    // Replace with your real creation logic later. For now, just echoes success.
    @AuraEnabled
    public static String signUpForShift(Id shiftId, String firstName, String lastName, String email) {
        if (shiftId == null) throw new AuraHandledException('Missing shiftId');
        // TODO: insert your actual signup record here.
        return 'OK';
    }
}