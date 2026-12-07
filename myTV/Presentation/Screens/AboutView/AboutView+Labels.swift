//
//  AboutView+Labels.swift
//  myTV
//
//  Created by Anurag Chourasia on 26/01/26.
//

import LocalizationKit
import DeveloperProfileKit

extension AboutView {
    var profileLabels: DeveloperProfileLabels {
        var labels = DeveloperProfileLabels()
        labels.appInformation = viewModel.appInfoTitle
        labels.version = viewModel.appVersionPrefix
        labels.disclaimer = viewModel.disclaimerTitle
        labels.social = viewModel.socialTitle
        labels.readMore = String(\MyTVStrings.readMore)
        labels.showLess = String(\MyTVStrings.showLess)
        labels.linkHint = String(\MyTVStrings.a11yOpenLinkHint)
        labels.errorTitle = viewModel.invalidLinkAlertTitle
        labels.errorMessage = viewModel.invalidLinkAlertMessage
        labels.okay = viewModel.invalidLinkAlertOk
        return labels
    }
}
