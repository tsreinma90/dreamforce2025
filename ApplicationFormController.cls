/* 
 * @treinman
 * Sample Apex class to serve as an input controller for Application Form 
 * with Volunteer Management's Volunteer Initiative, Job Position, or Job Position Shift.
 */

 public without sharing class ApplicationFormController {
    private String adminId;
    
    private final JobPosition job;

    public String recordId { get; set; }
    public String firstName { get; set; }
    public String lastName { get; set; }
    public String email { get; set; }
    public String phone { get; set; }
    public String summary { get; set; }
    public Boolean shouldCloseModal { get; set; }
    
    @AuraEnabled
public static String submitApplication(String jobId, String firstName, String lastName, String email, String phone, String summary, String startTime, String endTime) {
    try {
        String prefix = jobId != null && jobId.length() >= 3 ? jobId.substring(0,3) : null;
        
        JobPosition job = null;
        Id jobPositionId;
        Id shiftId = null;

        if (prefix == '1Qy') { // assume this is JobPositionShift Id prefix
            // Get parent JobPosition from the shift
            JobPositionShift shift = [
                SELECT Id, JobPositionId, StartDate, StartTime, EndDate, EndTime 
                FROM JobPositionShift 
                WHERE Id = :jobId 
                LIMIT 1
            ];
            jobPositionId = shift.JobPositionId;
            shiftId = shift.Id;
            
            // also retrieve JobPosition for related VolunteerInitiativeId
            job = [
                SELECT Id, VolunteerInitiativeId 
                FROM JobPosition 
                WHERE Id = :shift.JobPositionId 
                LIMIT 1
            ];
        } else {
            // treat jobId as a JobPosition Id
            job = [
                SELECT Id, VolunteerInitiativeId 
                FROM JobPosition 
                WHERE Id = :jobId 
                LIMIT 1
            ];
            jobPositionId = job.Id;
        }

        Id adminId = [SELECT Id FROM User WHERE Profile.Name = 'System Administrator' LIMIT 1][0].Id;

        ApplicationForm app = new ApplicationForm();
        app.Stage = 'Initiated';
        app.SubmissionDate = Date.today();
        app.ApplicationSummary = summary;
        app.UsageType = 'Onboarding';

        Id accountId = ApplicationFormController.findOrCreateAccountOrLead(app, firstName, lastName, email, phone, adminId);

        if (ApplicationFormController.alreadyHasAssignment(jobPositionId, accountId)) {
            return 'WARNING: You’ve already applied to this opportunity.';
        }

        insert app;
        ApplicationFormController.createApplicationFormRelation(jobPositionId, app.Id);

        JobPositionAssignment assignment = new JobPositionAssignment(
            AssignedAccountId = accountId,
            Status = 'Awaiting Approval',
            JobPositionId = jobPositionId,
            RelatedVolunteerInitiativeId = job.VolunteerInitiativeId
        );

        // if the ID itself is a JobPositionShift
        if (shiftId != null) {
            assignment.AssignedPositionShiftId = shiftId;
        } else if (startTime != null && endTime != null) {
            JobPositionShift shiftTaken = findOrCreateJobPositionShift(startTime, endTime, jobPositionId);
            assignment.AssignedPositionShiftId = shiftTaken.Id;

            if (shiftTaken.StartDate != null) {
                assignment.ScheduledStartTime = DateTime.newInstance(shiftTaken.StartDate, shiftTaken.StartTime);
            }
            if (shiftTaken.EndDate != null) {
                assignment.ScheduledEndTime = DateTime.newInstance(shiftTaken.EndDate, shiftTaken.EndTime);
            }
        }

        insert assignment;
        return assignment.Id;
    } catch (Exception e) {
        return 'ERROR: ' + e.getMessage();
    }
}

    public ApplicationFormController() {
        ApexPages.getMessages().clear();
        //this.recordId = ApexPages.currentPage().getParameters().get('recordId');
        //this.job = [SELECT Id, VolunteerInitiativeId FROM JobPosition WHERE Id = :this.recordId LIMIT 1];
        //this.adminId =  [SELECT Id FROM User WHERE Profile.Name = 'System Administrator' LIMIT 1][0].Id;
    }

    public ApplicationFormController(ApexPages.StandardController stdController) {
        ApexPages.getMessages().clear();
        this.recordId = stdController.getId();
        
        this.job = [SELECT Id, VolunteerInitiativeId FROM JobPosition WHERE Id = :this.recordId LIMIT 1];
        this.adminId =  [SELECT Id FROM User WHERE Profile.Name = 'System Administrator' LIMIT 1][0].Id;
    }

    public PageReference doSave() {
        ApexPages.getMessages().clear();

        try {
            ApplicationForm app = new ApplicationForm();
            app.Stage = 'Initiated';
            app.SubmissionDate = Date.today();
            app.ApplicationSummary = summary;
            app.UsageType = 'Onboarding';

            // Step 1: Find or create person
            Id accountId = findOrCreateAccountOrLead(app, firstName, lastName, email, phone, adminId);

            // Step 2: Check for existing assignment
            if (alreadyHasAssignment(recordId, accountId)) {
                ApexPages.addMessage(new ApexPages.Message(ApexPages.Severity.WARNING,
                    'You’ve already applied to this opportunity.'));
                return null;
            }

            // Step 3: Save ApplicationForm
            insert app;
            
            // Step 4: Link ApplicationForm to original record
            createApplicationFormRelation(recordId, app.Id);

            // Step 5: Create JobPositionAssignment
            JobPositionAssignment assignment = new JobPositionAssignment();
            assignment.AssignedAccountId = accountId;
            assignment.Status = 'New';
            assignment.JobPositionId = recordId;
            assignment.RelatedVolunteerInitiativeId  = this.job.VolunteerInitiativeId;
           
            insert assignment;

            ApexPages.addMessage(new ApexPages.Message(ApexPages.Severity.CONFIRM,
                'Application submitted successfully!'));

        } catch (Exception e) {
            ApexPages.addMessage(new ApexPages.Message(ApexPages.Severity.ERROR,
                'Error saving application: ' + e.getMessage()));
        }

        return null;
    }

    private static Boolean alreadyHasAssignment(String recordId, Id accountId) {
        if (String.isBlank(recordId) || accountId == null) return false;

        String prefix = recordId.substring(0, 3);
        String query = '';

        if (Schema.SObjectType.VolunteerInitiative.getKeyPrefix() == prefix) {
            query = 'SELECT Id FROM JobPositionAssignment WHERE RelatedVolunteerInitiativeId = :recordId AND AssignedAccountId = :accountId LIMIT 1';
        } else if (Schema.SObjectType.JobPosition.getKeyPrefix() == prefix) {
            query = 'SELECT Id FROM JobPositionAssignment WHERE JobPositionId = :recordId AND AssignedAccountId = :accountId LIMIT 1';
        } else if (Schema.SObjectType.JobPositionShift.getKeyPrefix() == prefix) {
            query = 'SELECT Id FROM JobPositionAssignment WHERE AssignedPositionShiftId = :recordId AND AssignedAccountId = :accountId LIMIT 1';
        }

        if (query != '') {
            List<SObject> results = Database.query(query);
            return !results.isEmpty();
        }

        return false;
    }

    private static Id findOrCreateAccountOrLead(ApplicationForm app, String firstName, String lastName, String email, String phone, String ownerId) {
        // Try Lead first
        /*List<Lead> leads = [SELECT Id FROM Lead WHERE Email = :email LIMIT 1];
        if (!leads.isEmpty()) {
            app.LeadId = leads[0].Id;
        }*/

        // Try Account next
        List<Account> accounts = [SELECT Id FROM Account WHERE PersonEmail = :email AND IsPersonAccount = true LIMIT 1];
        if (!accounts.isEmpty()) {
            app.AccountId = accounts[0].Id;
            return accounts[0].Id;
        }

        // Create Person Account
        Id personAccountRecordTypeId = [SELECT Id FROM RecordType WHERE SObjectType = 'Account' AND IsPersonType = true LIMIT 1].Id;

        Account newAccount = new Account(
            FirstName = firstName,
            LastName = lastName,
            PersonEmail = email,
            Phone = phone,
            RecordTypeId = personAccountRecordTypeId,
            OwnerId = ownerId
        );
        
        System.debug('***' + newAccount);

        insert newAccount;
        app.AccountId = newAccount.Id;
        return newAccount.Id;
    }

    private static void createApplicationFormRelation(String recordId, Id appId) {
        if (String.isNotBlank(recordId) && appId != null) {
            ApplicationFormRelation relation = new ApplicationFormRelation(
                ApplicationFormId = appId,
                ReferenceRecordId = recordId,
                Name = generateRandomString(10)
            );
            insert relation;
        }
    }

    public static JobPositionShift findOrCreateJobPositionShift(String startTime, String endTime, String jobPositionId) {
        // Convert time strings to Time values
        Time parsedStart = parseTimeString(startTime);
        Time parsedEnd = parseTimeString(endTime);
    
        // Query for existing shift
        List<JobPositionShift> existing = [
            SELECT Id,
            StartTime,
            EndTime, 
            JobPositionId,
            StartDate,
            EndDate
            FROM JobPositionShift 
            WHERE StartTime = :parsedStart AND EndTime = :parsedEnd 
            AND JobPositionId =: jobPositionId
            LIMIT 1
        ];
    
        if (!existing.isEmpty()) {
            return existing[0];
        }
    	
        JobPosition jp = [SELECT StartDate, EndDate FROM JobPosition WHERE Id =: jobPositionId LIMIT 1];
        
        // Create new shift if not found
        JobPositionShift newShift = new JobPositionShift(
            StartTime = parsedStart,
            EndTime = parsedEnd,
            JobPositionId = jobPositionId
        );
    	
        if (jp.StartDate != null) {
            newShift.StartDate = jp.StartDate;
        }
        
        if (jp.EndDate != null) {
            newShift.EndDate = jp.EndDate;
        }
        
        insert newShift;
        return [SELECT Id, StartTime, EndTime, JobPositionId, StartDate, EndDate FROM JobPositionShift WHERE Id =: newShift.Id LIMIT 1];
    }
    
    private static String generateRandomString(Integer length) {
        final String chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789';
        String result = '';
        while (result.length() < length) {
            Integer idx = Math.mod(Math.abs(Crypto.getRandomInteger()), chars.length());
            result += chars.substring(idx, idx + 1);
        }
        return result;
    }

    private static Time parseTimeString(String input) {
        input = input.trim().toLowerCase();
    
        // Example: "5:30 pm"
        List<String> parts = input.split(':');
        Integer hour = Integer.valueOf(parts[0]);
        Integer minute = Integer.valueOf(parts[1].substring(0, 2));
        String meridian = parts[1].substring(3).toLowerCase();
    
        if (meridian == 'pm' && hour != 12) {
            hour += 12;
        } else if (meridian == 'am' && hour == 12) {
            hour = 0;
        }
    
        return Time.newInstance(hour, minute, 0, 0);
    }
}