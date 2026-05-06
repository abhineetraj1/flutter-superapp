import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:mongo_dart/mongo_dart.dart';

class DatabaseService {
  static final DatabaseService _instance = DatabaseService._internal();
  factory DatabaseService() => _instance;
  DatabaseService._internal();

  Db? _db;
  static const String _dbUrl = 'mongodb://10.0.2.2:27017/recruite';

  // Collections
  DbCollection? get users => _db?.collection('users');
  DbCollection? get companies => _db?.collection('companies');
  DbCollection? get jobs => _db?.collection('jobs');
  DbCollection? get applications => _db?.collection('applications');
  DbCollection? get events => _db?.collection('events');
  DbCollection? get courses => _db?.collection('courses');

  Future<void> connect({int maxRetries = 3}) async {
    if (_db != null && _db!.isConnected) {
      print("Already connected to MongoDB.");
      return;
    }

    int attempts = 0;
    while (attempts < maxRetries) {
      try {
        if (_db != null) {
          try { await _db!.close(); } catch (_) {}
        }
        _db = await Db.create(_dbUrl);
        await _db!.open();
        print('Connected to MongoDB');

        // Ensure the database and required collections exist
        final existingCollections = await _db!.getCollectionNames();
        final requiredCollections = ['users', 'companies', 'jobs', 'applications', 'events', 'courses'];
        for (var collection in requiredCollections) {
          if (!existingCollections.contains(collection)) {
            await _db!.createCollection(collection);
            print('Created collection: $collection');
          }
        }
        return;
      } catch (e) {
        attempts++;
        print('Error connecting to MongoDB (Attempt $attempts/$maxRetries): $e');
        _db = null; // Clear the broken instance so it can retry later
        if (attempts >= maxRetries) {
          rethrow;
        }
        await Future.delayed(const Duration(seconds: 2));
      }
    }
  }

  Future<void> _ensureConnected() async {
    if (_db == null || !_db!.isConnected) {
      await connect();
    }
  }

  Future<void> close() async {
    if (_db != null) {
      await _db!.close();
      _db = null;
      print('MongoDB connection closed');
    }
  }

  String _hashPassword(String password) {
    final bytes = utf8.encode(password);
    final digest = sha256.convert(bytes);
    return digest.toString();
  }

  // --- AUTH FUNCTIONS ---

  Future<Map<String, dynamic>?> signUp({
    required String name,
    required String password,
    required String identifier,
    required String userType, // 'user' or 'company'
  }) async {
    await _ensureConnected();
    final hashedPassword = _hashPassword(password);
    final collection = userType == 'user' ? users : companies;
    final key = 'email';

    final existing = await collection?.findOne({key: identifier});
    if (existing != null) {
      throw 'An account with this $key already exists.';
    }

    WriteResult? result;
    if (userType == 'user') {
      result = await collection?.insertOne({
        'name': name,
        'email': identifier,
        'phone': '',
        'password': hashedPassword,
        'education': [],
        'projects': [],
        'experience': [],
        'certifications': [],
        'volunteer': [],
        'languages': [],
        'rewards': [],
        'patents': [],
        'research_papers': [],
        'skills': [],
      });
    } else {
      result = await collection?.insertOne({
        'name': name,
        'email': identifier,
        'phone': '',
        'password': hashedPassword,
        'jobs': [],
      });
    }

    if (result?.isSuccess ?? false) {
      final doc = await collection?.findOne({key: identifier});
      return doc;
    }
    return null;
  }

  Future<Map<String, dynamic>?> login({
    required String identifier,
    required String password,
    required String userType, // 'user' or 'company'
  }) async {
    await _ensureConnected();
    final hashedPassword = _hashPassword(password);
    final collection = userType == 'user' ? users : companies;
    final key = 'email';

    final account = await collection?.findOne(
      where.eq(key, identifier).eq('password', hashedPassword),
    );

    return account;
  }

  Future<void> reloadUser(ObjectId userId, String userType, Function(Map<String, dynamic>) onReload) async {
    await _ensureConnected();
    final collection = userType == 'user' ? users : companies;
    final user = await collection?.findOne(where.id(userId));
    if (user != null) onReload(user);
  }

  // --- USER PROFILE FUNCTIONS ---

  Future<bool> updateUserProfile(ObjectId userId, Map<String, dynamic> data) async {
    await _ensureConnected();
    final result = await users?.updateOne(where.id(userId), {r'$set': data});
    return result?.isSuccess ?? false;
  }

  Future<bool> addUserArrayItem(ObjectId userId, String arrayName, Map<String, dynamic> item) async {
    await _ensureConnected();
    final result = await users?.updateOne(where.id(userId), modify.push(arrayName, item));
    return result?.isSuccess ?? false;
  }

  Future<bool> updateUserArrayItem(ObjectId userId, String arrayName, int index, Map<String, dynamic> updatedItem) async {
    await _ensureConnected();
    final user = await users?.findOne(where.id(userId));
    if (user != null && user[arrayName] is List) {
      List updatedArray = List.from(user[arrayName]);
      if (index >= 0 && index < updatedArray.length) {
        updatedArray[index] = updatedItem;
        final result = await users?.updateOne(where.id(userId), modify.set(arrayName, updatedArray));
        return result?.isSuccess ?? false;
      }
    }
    return false;
  }

  Future<bool> removeUserArrayItem(ObjectId userId, String arrayName, int index) async {
    await _ensureConnected();
    final user = await users?.findOne(where.id(userId));
    if (user != null && user[arrayName] is List) {
      List updatedArray = List.from(user[arrayName]);
      if (index >= 0 && index < updatedArray.length) {
        updatedArray.removeAt(index);
        final result = await users?.updateOne(where.id(userId), modify.set(arrayName, updatedArray));
        return result?.isSuccess ?? false;
      }
    }
    return false;
  }

  Future<bool> updateAccountDetails(ObjectId id, String type, String name, String email, String phone, String? newPassword) async {
    await _ensureConnected();
    final collection = type == 'user' ? users : companies;

    final updateDoc = {
      'name': name,
      'email': email,
      'phone': phone,
    };

    if (newPassword != null && newPassword.isNotEmpty) {
      updateDoc['password'] = _hashPassword(newPassword);
    }

    final result = await collection?.updateOne(where.id(id), {r'$set': updateDoc});
    return result?.isSuccess ?? false;
  }

  // --- COMPANY/JOB FUNCTIONS ---

  Future<ObjectId?> postJob(ObjectId companyId, Map<String, dynamic> jobData) async {
    await _ensureConnected();
    jobData['companyId'] = companyId;
    jobData['postedAt'] = DateTime.now();
    jobData['status'] = 'active'; // Default status
    final result = await jobs?.insertOne(jobData);
    return result?.id;
  }

  Future<List<Map<String, dynamic>>> getJobs() async {
    await _ensureConnected();
    // Only show active jobs to users
    final jobList = await jobs?.find(where.eq('status', 'active').sortBy('postedAt', descending: true)).toList();
    return jobList ?? [];
  }

  Future<List<Map<String, dynamic>>> getCompanyJobs(ObjectId companyId) async {
    await _ensureConnected();
    final jobList = await jobs?.find(where.eq('companyId', companyId).sortBy('postedAt', descending: true)).toList();
    return jobList ?? [];
  }

  Future<bool> updateJobStatus(ObjectId jobId, String status) async {
    await _ensureConnected();
    final result = await jobs?.updateOne(where.id(jobId), modify.set('status', status));
    return result?.isSuccess ?? false;
  }

  // --- APPLICATION FUNCTIONS ---

  Future<bool> applyForJob(ObjectId userId, ObjectId jobId) async {
    await _ensureConnected();
    // Check if already applied
    final existing = await applications?.findOne(where.eq('userId', userId).eq('jobId', jobId));
    if (existing != null) {
      throw 'You have already applied for this job.';
    }

    final result = await applications?.insertOne({
      'userId': userId,
      'jobId': jobId,
      'status': 'applied', // e.g., applied, viewed, accepted, rejected
      'appliedAt': DateTime.now(),
    });
    return result?.isSuccess ?? false;
  }

  Future<List<Map<String, dynamic>>> getApplicationsForUser(ObjectId userId) async {
    await _ensureConnected();
    final pipeline = [
      {
        r'$match': {'userId': userId}
      },
      {
        r'$lookup': {
          'from': 'jobs',
          'localField': 'jobId',
          'foreignField': '_id',
          'as': 'job'
        }
      },
      {r'$unwind': {'path': r'$job', 'preserveNullAndEmptyArrays': true}},
      {
        r'$lookup': {
          'from': 'companies',
          'localField': 'job.companyId',
          'foreignField': '_id',
          'as': 'company'
        }
      },
      {r'$unwind': {'path': r'$company', 'preserveNullAndEmptyArrays': true}},
      {r'$sort': {'appliedAt': -1}}
    ];
    return await applications?.aggregateToStream(pipeline).toList() ?? [];
  }

  Future<List<Map<String, dynamic>>> getJobApplicants(ObjectId jobId) async {
    await _ensureConnected();
    final pipeline = [
      {
        r'$match': {'jobId': jobId}
      },
      {
        r'$lookup': {
          'from': 'users',
          'localField': 'userId',
          'foreignField': '_id',
          'as': 'user'
        }
      },
      {r'$unwind': r'$user'},
      {r'$sort': {'appliedAt': -1}}
    ];
    return await applications?.aggregateToStream(pipeline).toList() ?? [];
  }

  Future<bool> updateApplicationStatus(ObjectId appId, String status) async {
    await _ensureConnected();
    final result = await applications?.updateOne(where.id(appId), modify.set('status', status));
    return result?.isSuccess ?? false;
  }

  // --- EVENT FUNCTIONS ---

  Future<void> postEvent(ObjectId companyId, Map<String, dynamic> eventData) async {
    await _ensureConnected();
    eventData['companyId'] = companyId;
    eventData['attendees'] = [];
    await events?.insertOne(eventData);
  }

  Future<void> updateEvent(ObjectId eventId, Map<String, dynamic> eventData) async {
    await _ensureConnected();
    final updateDoc = {
      r'$set': {
        'name': eventData['name'],
        'description': eventData['description'],
        'benefits': eventData['benefits'],
        'venue': eventData['venue'],
        'datetime': eventData['datetime'],
      }
    };
    await events?.updateOne(where.eq('_id', eventId), updateDoc);
  }

  Future<List<Map<String, dynamic>>> getEvents({String? query, String? status}) async {
    await _ensureConnected();
    var selector = where;

    if (query != null && query.isNotEmpty) {
      selector = selector.match('name', query, caseInsensitive: true);
    }

    if (status == 'Upcoming') {
      selector = selector.gte('datetime', DateTime.now());
    } else if (status == 'Past') {
      selector = selector.lt('datetime', DateTime.now());
    }

    final eventList = await events?.find(selector.sortBy('datetime')).toList();
    return eventList ?? [];
  }

  Future<void> registerForEvent(ObjectId userId, ObjectId eventId) async {
    await _ensureConnected();
    await events?.updateOne(
      where.eq('_id', eventId),
      modify.addToSet('attendees', userId),
    );
  }

  Future<List<Map<String, dynamic>>> getUserEvents(ObjectId userId) async {
    await _ensureConnected();
    final eventList = await events?.find(where.eq('attendees', userId).sortBy('datetime', descending: true)).toList();
    return eventList ?? [];
  }

  Future<List<Map<String, dynamic>>> getCompanyEvents(ObjectId companyId) async {
    await _ensureConnected();
    final eventList = await events?.find(where.eq('companyId', companyId).sortBy('datetime', descending: true)).toList();
    return eventList ?? [];
  }

  Future<List<Map<String, dynamic>>> getEventAttendees(ObjectId eventId) async {
    await _ensureConnected();
    final event = await events?.findOne(where.eq('_id', eventId));
    if (event == null || event['attendees'] == null) return [];
    
    List<dynamic> attendeeIds = event['attendees'];
    if (attendeeIds.isEmpty) return [];

    final usersList = await users?.find(where.oneFrom('_id', attendeeIds)).toList();
    return usersList ?? [];
  }

  // --- COURSE FUNCTIONS ---

  Future<void> postCourse(ObjectId companyId, Map<String, dynamic> courseData) async {
    await _ensureConnected();
    courseData['companyId'] = companyId;
    courseData['attendees'] = [];
    await courses?.insertOne(courseData);
  }

  Future<void> updateCourse(ObjectId courseId, Map<String, dynamic> courseData) async {
    await _ensureConnected();
    final updateDoc = {
      r'$set': {
        'name': courseData['name'],
        'price': courseData['price'],
        'description': courseData['description'],
        'benefits': courseData['benefits'],
        'datetime': courseData['datetime'],
        'domain': courseData['domain'],
      }
    };
    await courses?.updateOne(where.eq('_id', courseId), updateDoc);
  }

  Future<List<Map<String, dynamic>>> getCompanyCourses(ObjectId companyId, {String? status}) async {
    await _ensureConnected();
    var selector = where.eq('companyId', companyId);
    
    if (status == 'Open') {
      selector = selector.gte('datetime', DateTime.now());
    } else if (status == 'Closed') {
      selector = selector.lt('datetime', DateTime.now());
    }

    final courseList = await courses?.find(selector.sortBy('datetime', descending: true)).toList();
    return courseList ?? [];
  }

  Future<List<Map<String, dynamic>>> getCourses({String? query}) async {
    await _ensureConnected();
    var selector = where;

    if (query != null && query.isNotEmpty) {
      selector = where.raw({
        r'$or': [
          {'name': {r'$regex': query, r'$options': 'i'}},
          {'description': {r'$regex': query, r'$options': 'i'}}
        ]
      });
    }

    final courseList = await courses?.find(selector.sortBy('datetime')).toList();
    return courseList ?? [];
  }

  Future<void> registerForCourse(ObjectId userId, ObjectId courseId) async {
    await _ensureConnected();
    await courses?.updateOne(
      where.eq('_id', courseId),
      modify.addToSet('attendees', userId),
    );
  }

  Future<List<Map<String, dynamic>>> getUserCourses(ObjectId userId) async {
    await _ensureConnected();
    final courseList = await courses?.find(where.eq('attendees', userId).sortBy('datetime', descending: true)).toList();
    return courseList ?? [];
  }

  Future<List<Map<String, dynamic>>> getCourseAttendees(ObjectId courseId) async {
    await _ensureConnected();
    final course = await courses?.findOne(where.eq('_id', courseId));
    if (course == null || course['attendees'] == null) return [];
    
    List<dynamic> attendeeIds = course['attendees'];
    if (attendeeIds.isEmpty) return [];

    final usersList = await users?.find(where.oneFrom('_id', attendeeIds)).toList();
    return usersList ?? [];
  }
}