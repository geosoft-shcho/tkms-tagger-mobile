import 'package:fluent_ui/fluent_ui.dart';
import 'package:provider/provider.dart';

import '../../../domain/entities/simulated_case.dart';
import '../../app_view_model.dart';
import '../themes/app_theme.dart';

/// 개발용 `상황 바꾸기`. 디버그 빌드에서만 쓴다.
class SimulationMenu extends StatelessWidget {
  const SimulationMenu({super.key});

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<AppViewModel>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.GAP_XS,
      children: [
        Text('상황 바꾸기 (개발용)', style: context.labelStyle),
        SizedBox(
          height: AppSizes.TOUCH,
          child: ComboBox<SimulatedCase>(
            isExpanded: true,
            value: viewModel.simulation,
            items: [
              for (final simulation in SimulatedCase.values)
                ComboBoxItem(value: simulation, child: Text(simulation.label)),
            ],
            onChanged: (simulation) {
              if (simulation != null) viewModel.didTapSimulation(simulation);
            },
          ),
        ),
      ],
    );
  }
}
