# org-jira mode

[![Join the chat at https://gitter.im/org-jira/Lobby](https://badges.gitter.im/org-jira/Lobby.svg)](https://gitter.im/org-jira/Lobby?utm_source=badge&utm_medium=badge&utm_campaign=pr-badge&utm_content=badge)
[![MELPA](http://melpa.org/packages/org-jira-badge.svg)](http://melpa.org/#/org-jira)

Use Jira in Emacs org-mode.

Sample of an org-jira buffer with a ticket synced using the
`org-jira-get-issues-from-custom-jql` functionality:

```org
* AHU-Tickets
** TODO [#C] a sample ticket with priority, in my AHU project           :AHU_39:
:PROPERTIES:
:assignee: Matthew Carter
:filename: this-years-work
:reporter: Matthew Carter
:type:     Story
:priority: Medium
:status:   To Do
:created:  2019-01-24T23:24:54.321-0500
:updated:  2021-07-19T18:40:30.722-0400
:ID:       AHU-39
:CUSTOM_ID: AHU-39
:type-id:  10100
:END:
:LOGBOOK:
CLOCK: [2022-02-24 Thu 20:30]--[2022-02-24 Thu 20:35] =>  0:05
  :id: 10359
  Sample time clock entry
:END:
*** description: [[https://example.atlassian.net/browse/AHU-39][AHU-39]]
  The summary is here
*** Comment: Matthew Carter
:PROPERTIES:
:ID:       10680
:created:  2019-01-24T23:25:19.455-0500
:updated:  2019-01-24T23:27:36.125-0500
:END:
  a sample comment on 39

```

## TOC

<!-- markdown-toc start - Don't edit this section. Run M-x markdown-toc-refresh-toc -->
**Table of Contents**

- [org-jira mode](#org-jira-mode)
    - [TOC](#toc)
    - [Contributing](#contributing)
    - [Setup](#setup)
        - [Installation](#installation)
        - [Configuration](#configuration)
    - [Usage](#usage)
        - [Getting Started](#getting-started)
        - [Keybinds](#keybinds)
        - [Customization](#customization)
            - [Get Issues from Custom JQL](#get-issues-from-custom-jql)
            - [Streamlined transition flow](#streamlined-transition-flow)
            - [Basic auth via personal API tokens (secure'ish)](#basic-auth-via-personal-api-tokens-secureish)
                - [Extra basic auth note (thanks @mujo-hash)](#extra-basic-auth-note-thanks-mujo-hash)
            - [Using Bearer authentication with Personal Access Tokens](#using-bearer-authentication-with-personal-access-tokens)
            - [Last Resort Authorization workaround (NOT secure)](#last-resort-authorization-workaround-not-secure)
        - [Optimizations](#optimizations)
            - [Optimizing available actions for status changes](#optimizing-available-actions-for-status-changes)
    - [About](#about)
        - [Maintainer](#maintainer)
        - [License](#license)

<!-- markdown-toc end -->

## Contributing
![CONTRIBUTING.md](https://github.com/ahungry/org-jira/blob/master/CONTRIBUTING.md)

## Setup
### Installation
To install, just grab it off of MELPA (ensure your ~/.emacs already
has MELPA set up):

```lisp
(require 'package)
(add-to-list 'package-archives '("melpa" . "https://melpa.org/packages/") t)
(package-initialize)
```

Then run `M-x package-install RET org-jira RET` and you're done!
### Configuration

Create the `org-jira-working-dir` directory:

```lisp
(make-directory "~/.org-jira")
```

In your ~/.emacs, you should set the variable as such:

```conf
(setq jiralib-url "https://your-site.atlassian.net")
```

The first time you try and connect to jira you will be asked for your
username and password. Make sure to enter your username and not your
email if they are different. If you use two-step verification you will
need to create an [APItoken](https://confluence.atlassian.com/cloud/api-tokens-938839638.html)
and use that instead of your password.

If you don't want to enter your credentials (login/password) each time
you go to connect, you can add to your ~/.authinfo.gpg or ~/.authinfo
file, in a format similar to:

```conf
machine your-site.atlassian.net login you@example.com password yourPassword port 80
```
_Please note that in the authinfo file, port 443 should be specified
if your jiralib-url is https._

Issue creation and updates detect whether assignable users use Jira Cloud `accountId`
or Jira Server/Data Center `name`. If your server requires usernames, you
can explicitly select that format:

```lisp
(setq jiralib-user-identifier-field 'name)
```

Values in `org-jira-users` must then be Jira usernames (the API's `name`
field), which may differ from email addresses. Use `accountId` for Cloud,
or `auto` (the default) to detect the format from user records.

## Usage
### Getting Started
Use `M-x org-jira-create-issue` (`C-c ic`) in an Org buffer to create a Jira
issue from the prompted fields and insert it as a top-level heading at point,
like `org-jira-get-issue-here`.

Use `M-x org-jira-todo-to-jira` on an Org TODO heading to create a Jira
ticket from it. Select the project, issue type, assignee, priority, labels,
and components (choose `Done` to finish selecting components). Org formatting
in its description is converted to Jira wiki markup, including table headers.
The command also prompts for **Security Service** and **Company** when
those fields are available on the selected project's issue creation screen.
It discovers their field IDs and allowed choices from Jira. Multiple-choice
fields accept comma-separated selections; optional fields can be left blank.
It then asks for an optional feature issue key (leave blank for none) and a
board and active or future sprint (choose `No sprint` to skip). These are set
on the issue right after creation; if that fails, the issue is still created
and a message names what went wrong.
After creation, the heading is updated in place with the Jira link and
properties, preserving its level, local metadata, tags, and child notes.
If creation fails, the original TODO stays intact.

org-jira mode is easy to use, to get started (after installing this
library) try running `M-x org-jira-get-issues`.  You should see that
it pulls in all issues that are assigned to you.

Following that, you can try out some of the org-jira mode commands by
visiting one of the files (they're named after your Jira project code,
for example, 'EX.org' for a project named 'EX').
Use these commands from an issue heading or any of its child headings:

- `M-x org-jira-update-issue` (`C-c iu`): send the heading's title and other
  issue fields to Jira, then refresh the entry in place in the current buffer,
  preserving its heading level and local notes.
- `M-x org-jira-refresh-issue` (`C-c ir`): refresh the linked issue from Jira
  in place in the current buffer, preserving its heading level and local notes.
- `M-x org-jira-update-issue-labels` (`C-c il`): edit labels on the issue's
  property drawer and sync to Jira. Empty input clears all labels.
- `M-x org-jira-update-issue-feature-link` (`C-c iF`): enter a feature issue
  key, or leave blank to clear the link.
- `M-x org-jira-update-issue-sprint` (`C-c iS`): choose a board, then an active
  or future sprint. Fetches all available sprints in those states.

Comments and descriptions accept Org formatting when you create or update them:

| Org | Jira wiki markup |
| --- | --- |
| `=code=` or `~code~` | `{{code}}` |
| `/italic/` | `_italic_` |
| `*bold*` | `*bold*` |
| `_underline_` | `+underline+` |
| `+strike-through+` | `-strike-through-` |
| `[[https://example.com][label]]` | `[label\|https://example.com]` |

Org tables, source blocks, and example blocks are also converted. Code contents
and link targets remain literal. Refresh restores supported Jira formatting to
editable Org syntax, so later pushes preserve the formatting.
For buffers imported by older versions, refresh the issue before editing its
formatted text to load the Org representation.

To post a comment from the buffer, add a `Comment:` child heading, write its body,
and run `M-x org-jira-update-comment` (`C-c cu`) inside it. A comment without an
`:ID:` is created; a comment with an ID is updated. `M-x org-jira-add-comment`
(`C-c cc`) prompts for a new comment in the minibuffer.

The labels, feature-link, and sprint commands send only the selected field
to Jira and update the issue's Org property in the current buffer after success, without moving
the issue to a project file. They respect
`org-jira-property-overrides`. The feature-link and sprint field IDs default
to this project's existing mappings; configure them if your Jira uses others:

```lisp
(setq org-jira-feature-link-field 'customfield_11296
      org-jira-sprint-field 'customfield_11294)
```

These settings apply to both importing issues and editing them.

### Keybinds
Some of the important keybindings:

```lisp
(define-key org-jira-map (kbd "C-c pg") 'org-jira-get-projects)
(define-key org-jira-map (kbd "C-c ib") 'org-jira-browse-issue)
(define-key org-jira-map (kbd "C-c ig") 'org-jira-get-issues)
(define-key org-jira-map (kbd "C-c ij") 'org-jira-get-issues-from-custom-jql)
(define-key org-jira-map (kbd "C-c ih") 'org-jira-get-issues-headonly)
(define-key org-jira-map (kbd "C-c il") 'org-jira-update-issue-labels)
(define-key org-jira-map (kbd "C-c iF") 'org-jira-update-issue-feature-link)
(define-key org-jira-map (kbd "C-c iS") 'org-jira-update-issue-sprint)
(define-key org-jira-map (kbd "C-c iu") 'org-jira-update-issue)
(define-key org-jira-map (kbd "C-c iw") 'org-jira-progress-issue)
(define-key org-jira-map (kbd "C-c in") 'org-jira-progress-issue-next)
(define-key org-jira-map (kbd "C-c ia") 'org-jira-assign-issue)
(define-key org-jira-map (kbd "C-c ir") 'org-jira-refresh-issue)
(define-key org-jira-map (kbd "C-c iR") 'org-jira-refresh-issues-in-buffer)
(define-key org-jira-map (kbd "C-c ic") 'org-jira-create-issue)
(define-key org-jira-map (kbd "C-c ik") 'org-jira-copy-current-issue-key)
(define-key org-jira-map (kbd "C-c sc") 'org-jira-create-subtask)
(define-key org-jira-map (kbd "C-c sg") 'org-jira-get-subtasks)
(define-key org-jira-map (kbd "C-c cc") 'org-jira-add-comment)
(define-key org-jira-map (kbd "C-c cu") 'org-jira-update-comment)
(define-key org-jira-map (kbd "C-c wu") 'org-jira-update-worklogs-from-org-clocks)
(define-key org-jira-map (kbd "C-c tj") 'org-jira-todo-to-jira)
(define-key org-jira-map (kbd "C-c if") 'org-jira-get-issues-by-fixversion)
```

### Customization

#### Get Issues from Custom JQL

Run `org-jira-get-issues-from-custom-jql` (`C-c ij`) in an Org buffer
to insert query results as top-level headings at point, like
`org-jira-get-issue-here`. All configured queries insert into the same
buffer in order, without a project headline or a separate results file.
Legacy `:filename` entries are accepted but do not select the destination.

You can define one or more custom JQL queries as follows:

```
(setq org-jira-custom-jqls
  '(
    (:jql " project IN (EX, AHU) and createdDate < '2019-01-01' order by created DESC "
          :limit 10
          :filename "last-years-work")
    (:jql " project IN (EX, AHU) and createdDate >= '2019-01-01' order by created DESC "
          :limit 10
          :filename "this-years-work")
    (:jql "
project IN (EX, AHU)
and status IN ('To Do', 'In Development')
AND (labels = EMPTY or labels NOT IN ('FutureUpdate'))
order by priority, created DESC "
          :limit 20
          :filename "ex-ahu-priority-items")
    ))
```

To choose and run just one query, use
`M-x org-jira-get-issues-from-custom-jql-select` in an Org buffer.
Give queries an optional `:name` for the selection prompt:

```elisp
(setq org-jira-custom-jqls
      '((:name "My open issues"
         :jql "assignee = currentUser() AND resolution = Unresolved"
         :limit 100)
        (:name "Bugs"
         :jql "issuetype = Bug AND resolution = Unresolved"
         :limit 50)))
```

Queries without `:name` appear under their legacy `:filename`, or their JQL
text if neither key is set. Labels must be unique; add distinct `:name`
values if two queries have the same label. Only the chosen query runs, and
its results are inserted at point in the current Org buffer.

#### Streamlined transition flow

You can define your own streamlined issue progress flow as such:

```lisp
(defconst org-jira-progress-issue-flow
  '(("To Do" . "In Progress"
    ("In Progress" . "Done"))))
```
or using typical Emacs customize options, as its a defcustom.

This will allow you to quickly progress an issue based on its current
status, and what the next status should be.

If your Jira is set up to display a status in the issue differently
than what is shown in the button on Jira, your alist may look like
this (use the labels shown in the org-jira Status when setting it up,
or manually work out the workflows being used through
standard `C-c iw` options/usage):

```lisp
(defconst org-jira-progress-issue-flow
  '(("To Do" . "Start Progress")
    ("In Development" . "Ready For Review")
    ("Code Review" . "Done")
    ("Done" . "Reopen")))
```

#### Basic auth via personal API tokens (secure'ish)
Use a personal API token from here:

https://id.atlassian.com/manage/api-tokens

and your email address from here:

https://id.atlassian.com/manage-profile/email

and you should be able to work with basic auth, even if you are
required to auth via Google usually on the browser domain.

##### Extra basic auth note (thanks @mujo-hash)
For Basic Authentication on cloud Jira, an api token must be used now in place of a password:

https://developer.atlassian.com/cloud/jira/platform/basic-auth-for-rest-apis/

https://support.atlassian.com/atlassian-account/docs/manage-api-tokens-for-your-atlassian-account/

The self-hosted version of Jira appears to still support Basic Authentication with a user password:

https://developer.atlassian.com/server/jira/platform/basic-authentication/

#### Using Bearer authentication with Personal Access Tokens

Some JIRA instances might require usage of Authorization headers using Bearer
tokens as documented in [Using
PATs](https://confluence.atlassian.com/enterprise/using-personal-access-tokens-1026032365.html#UsingPersonalAccessTokens-UsingPATs)
Atlassian documentation.

As documented, PATs should be used without a username in Authorization header as
Bearer tokens. Following is an example of using PAT token stored in `authinfo`
to authenticate to JIRA:

```lisp
(setq jiralib-token
    (cons "Authorization"
          (concat "Bearer " (auth-source-pick-first-password
              :host "jira.company.com"))))
```

#### Last Resort Authorization workaround (NOT secure)
However, if all else fails (your Jira instance has disabled basic auth
entirely), you can still get in by copying your web browser's
cookie. Open up developer console and in the Network tab right click
the request for the JIRA page and select 'Copy request as cURL'. Paste
it into a file so you can copy out the value for the cookie
"cloud.session.token". Then set jiralib-token like this:

```lisp
(defconst jiralib-token
   '("Cookie" . "cloud.session.token=<YOUR COOKIE VALUE>"))
```

### Optimizations
It's possible some things in your Jira instance rarely if ever change - while org-jira
will dynamically query everything as needed, it makes use of some
variables/caching per-run of Emacs.  If you ever notice something was
changed on the Jira setup level, you may have to restart your Emacs
(or manually unset these variables).  By the same token, that makes it
possible to hardcode some of these values yourself, so org-jira never
needs to look them up.

Some samples may be:

#### Optimizing available actions for status changes
Take time inspecting jiralib-available-actions-cache variable as you
use org-jira, when you see the type of data it stores, you can then
just define it yourself, as such, so repeated usage will not need to
re-query the endpoints to get these lists:

```lisp
(defconst jiralib-available-actions-cache
  '(("To Do"
     ("71" . "Business Question")
     ("11" . "Start Progress"))
    ("Code Review"
     ("71" . "Business Question")
     ("91" . "Reject")
     ("171" . "Failed Peer Review")
     ("221" . "Done"))
    ("In Development"
     ("71" . "Business Question")
     ("21" . "Ready For Review")
     ("81" . "Reject")
     ("161" . "Stop Progress"))
    ("Done"
     ("71" . "Business Question")
     ("141" . "Re-open"))))
```

## About
### Maintainer

You can reach me directly: Matthew Carter <m@ahungry.com>, or file an
issue here on https://github.com/ahungry/org-jira.

### License

GPLv3
