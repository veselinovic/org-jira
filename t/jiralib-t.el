;;; jiralib-t.el --- ERT tests

;; Copyright (C) 2017 Matthew Carter <m@ahungry.com>
;;
;; Authors:
;; Matthew Carter <m@ahungry.com>
;;
;; Maintainer: Matthew Carter <m@ahungry.com>
;; URL: https://github.com/ahungry/org-jira
;; Version: 2.6.2
;; Keywords: ahungry jira org bug tracker
;; Package-Requires: ((emacs "24.5") (cl-lib "0.5") (request "0.2.0"))

;; This file is not part of GNU Emacs.

;; This program is free software: you can redistribute it and/or modify
;; it under the terms of the GNU General Public License as published by
;; the Free Software Foundation, either version 3 of the License, or
;; (at your option) any later version.

;; This program is distributed in the hope that it will be useful,
;; but WITHOUT ANY WARRANTY; without even the implied warranty of
;; MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
;; GNU General Public License for more details.

;; You should have received a copy of the GNU General Public License
;; along with this program.  If not, see
;; <http://www.gnu.org/licenses/> or write to the Free Software
;; Foundation, Inc., 51 Franklin Street, Fifth Floor, Boston, MA
;; 02110-1301, USA.

;;; Commentary:

;; This tests the extension to org-mode for syncing issues with JIRA
;; issue servers.

;;; News:

;;;; Changes since 0.0.0:
;; - Add some basic tests

;;; Code:

(require 'jiralib)

(ert-deftest jiralib-format-datetime-test ()
  (should
   (string= "2017-01-01T00:00:00.000+0000"
            (jiralib-format-datetime "2017-01-01 00:00:00"))))

(ert-deftest jiralib-worklog-import-filter-apply-uses-enabled-custom-filters-test ()
  (let* ((ranko-worklog '((id . "mine")
                          (author
                           (emailAddress . "foo@bar.com"))))
         (other-worklog '((id . "other")
                          (author
                           (emailAddress . "someone.else@mgb.ch"))))
         (jiralib-worklog-import--filters-alist
          (list
           (list t "Ranko worklogs only"
                 (lambda (worklog)
                   (when (string= "foo@bar.com"
                                  (cdr (assoc 'emailAddress
                                              (cdr (assoc 'author worklog)))))
                     worklog)))))
         (result (jiralib-worklog-import--filter-apply
                  (vector ranko-worklog other-worklog))))
    (should (equal (append result nil) (list ranko-worklog)))))

(ert-deftest jiralib-worklog-import-filter-apply-honors-explicit-predicates-test ()
  (let* ((ranko-worklog '((id . "mine")
                          (author
                           (emailAddress . "foo@bar.com"))))
         (other-worklog '((id . "other")
                          (author
                           (emailAddress . "someone.else@mgb.ch"))))
         (result
          (jiralib-worklog-import--filter-apply
           (vector ranko-worklog other-worklog)
           (list
            (lambda (worklog)
              (when (string= "foo@bar.com"
                             (cdr (assoc 'emailAddress
                                         (cdr (assoc 'author worklog)))))
                worklog))))))
    (should (equal (append result nil) (list ranko-worklog)))))

(ert-deftest jiralib-labels-unavailable-allows-manual-entry-test ()
  (let ((jiralib-url "https://example.com")
        (jiralib-token '("Authorization" . "test"))
        (jiralib-issue-regexp "test-[0-9]+")
        (jiralib-use-restapi t)
        (jiralib-labels-cache nil)
        (requests 0))
    (cl-letf (((symbol-function 'request)
               (lambda (url &rest settings)
                 (should (equal url "https://example.com/rest/api/2/label?startAt=0"))
                 (cl-incf requests)
                 (let ((response (make-request-response
                                  :status-code 404
                                  :data '((errorMessages . ["Not found"])))))
                   (funcall (plist-get settings :error)
                            :data nil :response response)
                   response)))
              ((symbol-function 'completing-read-multiple)
               (lambda (_prompt collection _predicate require-match &rest _args)
                 (should-not collection)
                 (should-not require-match)
                 '("new-label"))))
      (should (equal (org-jira-read-labels) '("new-label")))
      (should (= requests 1)))))

(ert-deftest jiralib-labels-pagination-and-cache-test ()
  (let ((jiralib-labels-cache nil)
        (pages '(((startAt . 0) (maxResults . 2) (isLast . :json-false)
                  (values . ["alpha" "beta"]))
                 ((startAt . 2) (maxResults . 2) (isLast . t)
                  (values . ["gamma"]))))
        (offsets nil))
    (cl-letf (((symbol-function 'jiralib-call)
               (lambda (method callback offset)
                 (should (equal method "getLabels"))
                 (should-not callback)
                 (push offset offsets)
                 (pop pages))))
      (should (equal (sort (copy-sequence (jiralib-get-labels)) #'string<)
                     '("alpha" "beta" "gamma")))
      (should (equal (jiralib-get-labels) jiralib-labels-cache))
      (should (equal (nreverse offsets) '(0 2))))))

(ert-deftest jiralib-labels-empty-response-does-not-crash-test ()
  (let ((jiralib-labels-cache nil))
    (cl-letf (((symbol-function 'jiralib-call) (lambda (&rest _args) nil)))
      (should-not (jiralib-get-labels)))))

(ert-deftest jiralib-rest-errors-remain-errors-test ()
  (let ((jiralib-url "https://example.com")
        (jiralib-complete-callback nil)
        (standard-output (get-buffer-create " *jiralib-test-errors*")))
    (dolist (case '(("/rest/api/2/label?startAt=0" 403 (404))
                    ("/rest/api/2/issue" 404 nil)))
      (cl-letf (((symbol-function 'request)
                 (lambda (_url &rest settings)
                   (let ((response (make-request-response :status-code (nth 1 case))))
                     (funcall (plist-get settings :error)
                              :data nil :response response)
                     response))))
        (should-error (jiralib--rest-call-it (car case)
                                           :allowed-status-codes (nth 2 case)))))))

(ert-deftest jiralib-rejected-creation-does-not-fetch-issue-test ()
  (let ((jiralib-token '("Authorization" . "test"))
        (jiralib-issue-regexp "test-[0-9]+")
        (jiralib-use-restapi t)
        (requests nil))
    (cl-letf (((symbol-function 'jiralib--rest-call-it)
               (lambda (api &rest _args)
                 (push api requests)
                 '((errorMessages . [])
                   (errors (assignee . "expected Object containing a name property"))))))
      (dolist (method '("createIssue" "createIssueWithParent"))
        (setq requests nil)
        (should-error (jiralib-call method nil '((fields (summary . "Upgrade")))))
        (should (equal requests '("/rest/api/2/issue")))))))

(ert-deftest jiralib-user-lookup-identifier-format-test ()
  (dolist (case '((name "ranko" username)
                  (accountId "cloud-123" accountId)))
    (let ((jiralib-url "https://example.com")
          (jiralib-user-identifier-field (nth 0 case))
          (jiralib-token '("Authorization" . "test"))
          (jiralib-issue-regexp "test-[0-9]+")
          (jiralib-use-restapi t))
      (cl-letf (((symbol-function 'request)
                 (lambda (url &rest settings)
                   (should (equal url "https://example.com/rest/api/2/user"))
                   (should (equal (plist-get settings :params)
                                  (list (cons (nth 2 case) (nth 1 case)))))
                   (make-request-response :status-code 200
                                          :data '((displayName . "Ranko"))))))
        (should (equal (jiralib-get-user (nth 1 case))
                       '((displayName . "Ranko"))))))))

(ert-deftest jiralib-create-fields-pagination-test ()
  (let ((jiralib-token t)
        (jiralib-issue-regexp "ahu-[0-9]+")
        (jiralib-use-restapi t)
        (pages '(((maxResults . 1) (startAt . 0) (total . 2) (isLast . :json-false)
                  (values . [((fieldId . "customfield_123") (name . "Security Service"))]))
                 ((maxResults . 1) (startAt . 1) (total . 2) (isLast . t)
                  (values . [((fieldId . "customfield_456") (name . "Company"))]))))
        offsets)
    (cl-letf (((symbol-function 'jiralib--rest-call-it)
               (lambda (path &rest settings)
                 (should (equal path "/rest/api/2/issue/createmeta/AHU/issuetypes/10001"))
                 (push (alist-get 'startAt (plist-get settings :params)) offsets)
                 (pop pages))))
      (should (equal (jiralib-call "getCreateFields" nil "AHU" "10001")
                     '(((fieldId . "customfield_123") (name . "Security Service"))
                       ((fieldId . "customfield_456") (name . "Company")))))
      (should (equal (reverse offsets) '(0 1))))))

(ert-deftest jiralib-get-board-sprints-paginates-without-state-filter-test ()
  (let ((jiralib-token t)
        (jiralib-use-restapi t)
        (jiralib-url "https://example.com")
        (jiralib-agile-page-size 2)
        (org-jira-sprints-read-history nil)
        offsets)
    (cl-letf (((symbol-function 'request)
               (lambda (url &rest settings)
                 (should (equal url "https://example.com/rest/agile/1.0/board/3/sprint"))
                 (let* ((query (plist-get settings :params))
                        (offset (or (alist-get 'startAt query) 0)))
                   (should-not (assq 'state query))
                   (push offset offsets)
                   (make-request-response
                    :status-code 200
                    :data (pcase offset
                            (0 '((startAt . 0) (maxResults . 1) (isLast . nil)
                                 (values . [((id . 6) (name . "Previous") (state . "closed"))])))
                            (1 '((startAt . 1) (maxResults . 1) (isLast . t)
                                 (values . [((id . 7) (name . "Current") (state . "active"))])))
                            (_ (ert-fail "Requested a page beyond the last sprint")))))))
              ((symbol-function 'completing-read)
               (lambda (_prompt collection &rest _args)
                 (should (equal collection '(("Previous" . 6) ("Current" . 7))))
                 "Previous")))
      (should (equal (org-jira-read-sprint 3) '("Previous" . 6)))
      (should (equal (nreverse offsets) '(0 1))))))

(ert-deftest jiralib-get-board-sprints-rejects-empty-nonfinal-page-test ()
  (let ((jiralib-token t)
        (jiralib-use-restapi t))
    (cl-letf (((symbol-function 'jiralib--rest-call-it)
               (lambda (&rest _args)
                 '((startAt . 0) (maxResults . 50) (isLast . :json-false)
                   (values . [])))))
      (should-error (jiralib-get-board-sprints 3)))))

(ert-deftest jiralib-board-sprints-preserves-async-callback-test ()
  (let ((jiralib-token t)
        (jiralib-use-restapi t)
        (jiralib-url "https://example.com")
        (jiralib-complete-callback nil)
        completion completed)
    (cl-letf (((symbol-function 'request)
               (lambda (url &rest settings)
                 (should (equal url "https://example.com/rest/agile/1.0/board/3/sprint"))
                 (should-not (plist-get settings :sync))
                 (setq completion (plist-get settings :complete))
                 (make-request-response))))
      (should-not (jiralib-call "getSprintsFromBoard"
                                (cl-function
                                 (lambda (&key data &allow-other-keys)
                                   (setq completed data)))
                                3))
      (should-not completed)
      (funcall completion :data '((isLast . t) (values . [((id . 7))])))
      (should (equal completed '((isLast . t) (values . [((id . 7))])))))))

(ert-deftest jiralib-progress-workflow-action-sends-worklog-as-update-test ()
  (let ((jiralib-token t)
        (jiralib-use-restapi t)
        sent)
    (cl-letf (((symbol-function 'jiralib--rest-call-it)
               (lambda (_path &rest args)
                 (setq sent (json-read-from-string (plist-get args :data)))
                 nil)))
      (jiralib-progress-workflow-action
       "CDC-1" "761"
       '((resolution (name . "Done")) (worklog (name . "1m"))))
      (should (equal (alist-get 'transition sent) '((id . "761"))))
      (should (equal (alist-get 'fields sent) '((resolution (name . "Done")))))
      (should (equal (alist-get 'update sent)
                     '((worklog . [((add (timeSpent . "1m")))])))))))

(ert-deftest jiralib-progress-workflow-action-omits-empty-sections-test ()
  (let ((jiralib-token t)
        (jiralib-use-restapi t)
        sent)
    (cl-letf (((symbol-function 'jiralib--rest-call-it)
               (lambda (_path &rest args)
                 (setq sent (json-read-from-string (plist-get args :data)))
                 nil)))
      (jiralib-progress-workflow-action "CDC-1" "761" nil)
      (should (equal sent '((transition (id . "761"))))))))

(provide 'jiralib-t)
;;; jiralib-t.el ends here
