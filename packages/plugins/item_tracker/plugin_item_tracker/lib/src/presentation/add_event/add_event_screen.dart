import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:item_tracker_domain/item_tracker_domain.dart';

import '../../i18n/strings.g.dart';
import '../common/item_tracker_l10n.dart';
import 'add_event_cubit.dart';

class AddEventScreen extends StatefulWidget {
  const AddEventScreen({super.key});

  @override
  State<AddEventScreen> createState() => _AddEventScreenState();
}

class _AddEventScreenState extends State<AddEventScreen> {
  final TextEditingController _title = TextEditingController();
  final TextEditingController _description = TextEditingController();
  final GlobalKey<FormState> _form = GlobalKey<FormState>();

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ItemTrackerTranslations$itemTracker$addEvent$es addEventStrings = itemTrackerStrings.itemTracker.addEvent;
    return Scaffold(
      appBar: AppTopBar(title: Text(addEventStrings.title)),
      body: BlocConsumer<AddEventCubit, AddEventState>(
        listener: (BuildContext context, AddEventState state) {
          if (state.status == AddEventStatus.saved) {
            context.pop();
          }
        },
        builder: (BuildContext context, AddEventState state) {
          final Object? error = state.error;
          String? fieldError(ValidationField field) =>
              error is ItemValidationException && error.field == field ? validationMessage(error) : null;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Expanded(
                child: Form(
                  key: _form,
                  // Una columna y no un ListView: el Form valida solo los
                  // campos construidos, y así lo están todos.
                  child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.md, AppSpacing.md),
                  child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
              if (error != null && error is! ItemValidationException)
                Text(errorMessage(error), style: TextStyle(color: Theme.of(context).colorScheme.error)),
              AppTextField(
                label: addEventStrings.eventTitle,
                controller: _title,
                autofocus: true,
                maxLength: ItemValidator.maxEventTitleLength,
                textInputAction: TextInputAction.next,
                errorText: fieldError(ValidationField.eventTitle),
                validator: (String? value) => validateWith(value, ItemValidator.eventTitle),
                onChanged: (String _) => context.read<AddEventCubit>().edited(),
              ),
              const SizedBox(height: AppSpacing.s300),
              AppTextField(
                label: addEventStrings.eventDescription,
                controller: _description,
                maxLines: 4,
                maxLength: ItemValidator.maxDescriptionLength,
                errorText: fieldError(ValidationField.eventDescription),
                validator: (String? value) => validateWith(value, ItemValidator.eventDescription),
                onChanged: (String _) => context.read<AddEventCubit>().edited(),
              ),
                  ],
                  ),
                  ),
                ),
              ),
              AppFooterActions(
                children: <Widget>[
                  AppButton(
                    label: addEventStrings.save,
                    icon: AppIcons.check,
                    expand: true,
                    isLoading: state.status == AddEventStatus.submitting,
                    onPressed: () {
                      if (_form.currentState?.validate() ?? false) {
                        context.read<AddEventCubit>().submit(title: _title.text, description: _description.text);
                      }
                    },
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}
